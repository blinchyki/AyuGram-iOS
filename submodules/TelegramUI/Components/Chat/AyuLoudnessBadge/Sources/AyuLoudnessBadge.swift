import Foundation
import UIKit
import AVFoundation
import SwiftSignalKit
import Display
import TelegramCore
import AccountContext
import OpusBinding
import SGSimpleSettings
import SGStrings

public final class AyuLoudnessAnalyzer {
    public static let shared = AyuLoudnessAnalyzer()

    private let lock = NSLock()
    private var verdicts: [String: AyuLoudVerdict] = [:]
    private var order: [String] = []
    let queue = Queue(name: "org.ayugram.loudness", qos: .utility)

    public func cached(_ key: String) -> AyuLoudVerdict? {
        self.lock.lock()
        defer {
            self.lock.unlock()
        }
        return self.verdicts[key]
    }

    func store(_ key: String, _ verdict: AyuLoudVerdict) {
        self.lock.lock()
        if self.verdicts[key] == nil {
            self.order.append(key)
        }
        self.verdicts[key] = verdict
        if self.order.count > 3000 {
            for item in self.order.prefix(500) {
                self.verdicts.removeValue(forKey: item)
            }
            self.order.removeFirst(500)
        }
        self.lock.unlock()
    }

    func analyze(path: String, isOpus: Bool) -> AyuLoudVerdict? {
        var accumulator = AyuLoudnessAccumulator()
        let ok: Bool
        if isOpus {
            ok = self.readOpus(path: path, into: &accumulator)
        } else {
            ok = self.readAsset(path: path, into: &accumulator)
        }
        if !ok {
            return nil
        }
        return accumulator.verdict()
    }

    private func readOpus(path: String, into accumulator: inout AyuLoudnessAccumulator) -> Bool {
        guard let reader = OggOpusReader(path: path) else {
            return false
        }
        accumulator.configure(sampleRate: 48000.0)
        let capacity = 5760 * 2
        var buffer = [Int16](repeating: 0, count: capacity)
        while !accumulator.isFull {
            let frames = buffer.withUnsafeMutableBytes { raw -> Int32 in
                return reader.readStereo(raw.baseAddress!, bufSize: Int32(capacity))
            }
            if frames < 0 {
                return false
            }
            if frames == 0 {
                break
            }
            buffer.withUnsafeBufferPointer { pointer in
                accumulator.consume(pointer, count: Int(frames), channels: 2)
            }
        }
        return accumulator.hasSamples
    }

    private func readAsset(path: String, into accumulator: inout AyuLoudnessAccumulator) -> Bool {
        let asset = AVURLAsset(url: URL(fileURLWithPath: path), options: [AVURLAssetPreferPreciseDurationAndTimingKey: false])
        guard let track = asset.tracks(withMediaType: .audio).first else {
            return false
        }
        guard let reader = try? AVAssetReader(asset: asset) else {
            return false
        }
        reader.timeRange = CMTimeRange(start: .zero, duration: CMTime(seconds: AyuLoudnessAccumulator.maxSeconds, preferredTimescale: 600))
        let sampleRate: Double = 16000.0
        let settings: [String: Any] = [
            AVFormatIDKey: kAudioFormatLinearPCM,
            AVLinearPCMBitDepthKey: 16,
            AVLinearPCMIsFloatKey: false,
            AVLinearPCMIsBigEndianKey: false,
            AVLinearPCMIsNonInterleaved: false,
            AVSampleRateKey: sampleRate,
            AVNumberOfChannelsKey: 1
        ]
        let output = AVAssetReaderTrackOutput(track: track, outputSettings: settings)
        output.alwaysCopiesSampleData = false
        guard reader.canAdd(output) else {
            return false
        }
        reader.add(output)
        guard reader.startReading() else {
            return false
        }
        accumulator.configure(sampleRate: sampleRate)
        var data = Data()
        while !accumulator.isFull, let sampleBuffer = output.copyNextSampleBuffer() {
            guard let blockBuffer = CMSampleBufferGetDataBuffer(sampleBuffer) else {
                continue
            }
            let length = CMBlockBufferGetDataLength(blockBuffer)
            if length <= 0 {
                continue
            }
            if data.count < length {
                data = Data(count: length)
            }
            let status = data.withUnsafeMutableBytes { raw -> OSStatus in
                return CMBlockBufferCopyDataBytes(blockBuffer, atOffset: 0, dataLength: length, destination: raw.baseAddress!)
            }
            if status != kCMBlockBufferNoErr {
                continue
            }
            data.withUnsafeBytes { raw in
                let samples = raw.bindMemory(to: Int16.self)
                accumulator.consume(samples, count: length / 2)
            }
        }
        reader.cancelReading()
        return accumulator.hasSamples
    }
}

public final class AyuLoudPillView: UIView {
    private let label = UILabel()
    private var compact = false

    public override init(frame: CGRect) {
        super.init(frame: frame)
        self.isUserInteractionEnabled = false
        self.backgroundColor = UIColor(white: 0.0, alpha: 0.5)
        self.layer.cornerCurve = .continuous
        self.label.textColor = .white
        self.label.textAlignment = .center
        self.addSubview(self.label)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(text: String, fontSize: CGFloat, compact: Bool) {
        self.compact = compact
        let font = AyuGramFontOverride.font(size: fontSize, weight: .bold) ?? UIFont.systemFont(ofSize: fontSize, weight: .bold)
        let attributed = NSMutableAttributedString()
        if let symbol = UIImage(systemName: "exclamationmark.triangle.fill", withConfiguration: UIImage.SymbolConfiguration(pointSize: fontSize * 0.9, weight: .bold))?.withTintColor(UIColor(red: 1.0, green: 0.8, blue: 0.2, alpha: 1.0), renderingMode: .alwaysOriginal) {
            let attachment = NSTextAttachment()
            attachment.image = symbol
            attachment.bounds = CGRect(x: 0.0, y: (font.capHeight - symbol.size.height) / 2.0, width: symbol.size.width, height: symbol.size.height)
            attributed.append(NSAttributedString(attachment: attachment))
        }
        if !compact {
            attributed.append(NSAttributedString(string: " " + text, attributes: [.font: font, .foregroundColor: UIColor.white]))
        }
        self.label.attributedText = attributed
        self.accessibilityLabel = text
        self.isAccessibilityElement = true
    }

    func measure(height: CGFloat) -> CGSize {
        let size = self.label.sizeThatFits(CGSize(width: 400.0, height: height))
        let width = self.compact ? height : ceil(size.width) + height * 0.8
        return CGSize(width: max(height, width), height: height)
    }

    public override func layoutSubviews() {
        super.layoutSubviews()
        self.layer.cornerRadius = self.bounds.height / 2.0
        self.label.frame = self.bounds
    }
}

public final class AyuLoudBadge {
    public enum Placement {
        case insideBottomLeft(CGRect)
        case insideTopCenter(CGRect)
        case trailing(CGRect, maxX: CGFloat, fallback: CGRect)
    }

    public let view = AyuLoudPillView(frame: CGRect())
    private let disposable = MetaDisposable()
    private var key: String?
    private var verdict: AyuLoudVerdict?
    private var placement: Placement?
    private var text: String = "Loud"
    private let height: CGFloat
    private let fontSize: CGFloat

    public init(height: CGFloat = 20.0, fontSize: CGFloat = 12.0) {
        self.height = height
        self.fontSize = fontSize
        self.view.isHidden = true
        self.view.alpha = 0.0
    }

    deinit {
        self.disposable.dispose()
    }

    public static func key(for file: TelegramMediaFile) -> String? {
        guard let id = file.id else {
            return nil
        }
        return "\(id.namespace)_\(id.id)"
    }

    public static func isAudible(_ file: TelegramMediaFile) -> Bool {
        if file.isAnimated || file.isSticker || file.isAnimatedSticker || file.isVideoSticker {
            return false
        }
        if file.isVoice || file.isInstantVideo || file.isVideo || file.isMusic {
            return true
        }
        return file.mimeType.hasPrefix("audio/")
    }

    private static func pathExtension(for file: TelegramMediaFile) -> String {
        if file.isVideo || file.isInstantVideo {
            return "mp4"
        }
        if let name = file.fileName {
            let ext = (name as NSString).pathExtension.lowercased()
            if !ext.isEmpty {
                return ext
            }
        }
        switch file.mimeType.lowercased() {
        case "audio/mpeg", "audio/mp3":
            return "mp3"
        case "audio/x-m4a", "audio/m4a", "audio/mp4", "audio/aac":
            return "m4a"
        case "audio/wav", "audio/x-wav":
            return "wav"
        case "audio/flac", "audio/x-flac":
            return "flac"
        case "audio/ogg", "audio/opus":
            return "ogg"
        default:
            return "mp3"
        }
    }

    private static func isOpus(_ file: TelegramMediaFile) -> Bool {
        if file.isVoice {
            return true
        }
        let mime = file.mimeType.lowercased()
        if mime == "audio/ogg" || mime == "audio/opus" {
            return true
        }
        let ext = ((file.fileName ?? "") as NSString).pathExtension.lowercased()
        return ext == "ogg" || ext == "opus" || ext == "oga"
    }

    public func update(context: AccountContext, file: TelegramMediaFile?, locale: String) {
        self.text = i18n("Ayu.LoudWarning.Badge", locale)
        guard AyuGramSettings.shared.extra.loudWarning, let file, AyuLoudBadge.isAudible(file), let key = AyuLoudBadge.key(for: file) else {
            self.key = nil
            self.disposable.set(nil)
            self.apply(verdict: nil, animated: false)
            return
        }
        if self.key == key {
            return
        }
        self.key = key
        if let cached = AyuLoudnessAnalyzer.shared.cached(key) {
            self.disposable.set(nil)
            self.apply(verdict: cached, animated: false)
            return
        }
        self.apply(verdict: nil, animated: false)
        let isOpus = AyuLoudBadge.isOpus(file)
        let analyzer = AyuLoudnessAnalyzer.shared
        let signal = context.engine.resources.data(resource: EngineMediaResource(file.resource), pathExtension: AyuLoudBadge.pathExtension(for: file))
        |> filter { $0.isComplete }
        |> take(1)
        |> mapToSignal { data -> Signal<AyuLoudVerdict?, NoError> in
            return Signal { subscriber in
                if let cached = analyzer.cached(key) {
                    subscriber.putNext(cached)
                    subscriber.putCompletion()
                    return EmptyDisposable
                }
                let verdict = analyzer.analyze(path: data.storagePath, isOpus: isOpus)
                if let verdict {
                    analyzer.store(key, verdict)
                }
                subscriber.putNext(verdict)
                subscriber.putCompletion()
                return EmptyDisposable
            }
            |> runOn(analyzer.queue)
        }
        |> deliverOnMainQueue
        self.disposable.set(signal.start(next: { [weak self] verdict in
            guard let self, self.key == key else {
                return
            }
            self.apply(verdict: verdict, animated: true)
        }))
    }

    public func place(in host: UIView, _ placement: Placement) {
        self.placement = placement
        if self.view.superview !== host {
            host.addSubview(self.view)
        } else if host.subviews.last !== self.view {
            host.bringSubviewToFront(self.view)
        }
        self.layout()
    }

    private var isShown: Bool {
        guard let verdict = self.verdict else {
            return false
        }
        return verdict != .normal
    }

    private func apply(verdict: AyuLoudVerdict?, animated: Bool) {
        self.verdict = verdict
        let shown = self.isShown
        if shown {
            self.layout()
            if self.view.isHidden {
                self.view.isHidden = false
                if animated {
                    self.view.alpha = 0.0
                    self.view.transform = CGAffineTransform(scaleX: 0.6, y: 0.6)
                    UIView.animate(withDuration: 0.35, delay: 0.0, usingSpringWithDamping: 0.7, initialSpringVelocity: 0.0, options: [.allowUserInteraction], animations: {
                        self.view.alpha = 1.0
                        self.view.transform = .identity
                    }, completion: nil)
                } else {
                    self.view.alpha = 1.0
                    self.view.transform = .identity
                }
            }
        } else {
            self.view.layer.removeAllAnimations()
            self.view.isHidden = true
            self.view.alpha = 0.0
            self.view.transform = .identity
        }
    }

    private func layout() {
        guard let placement = self.placement, self.isShown else {
            return
        }
        let transform = self.view.transform
        self.view.transform = .identity
        defer {
            self.view.transform = transform
        }
        switch placement {
        case let .insideBottomLeft(rect):
            self.view.configure(text: self.text, fontSize: self.fontSize, compact: false)
            var size = self.view.measure(height: self.height)
            if size.width > rect.width - 110.0 {
                self.view.configure(text: self.text, fontSize: self.fontSize, compact: true)
                size = self.view.measure(height: self.height)
            }
            self.view.frame = CGRect(origin: CGPoint(x: rect.minX + 8.0, y: rect.maxY - 8.0 - size.height), size: size)
        case let .insideTopCenter(rect):
            self.view.configure(text: self.text, fontSize: self.fontSize, compact: false)
            let size = self.view.measure(height: self.height)
            self.view.frame = CGRect(origin: CGPoint(x: floor(rect.midX - size.width / 2.0), y: rect.minY + 14.0), size: size)
        case let .trailing(rect, maxX, fallback):
            self.view.configure(text: self.text, fontSize: self.fontSize, compact: false)
            var size = self.view.measure(height: self.height)
            let x = rect.maxX + 6.0
            if x + size.width <= maxX {
                self.view.frame = CGRect(origin: CGPoint(x: x, y: floor(rect.midY - size.height / 2.0)), size: size)
            } else {
                self.view.configure(text: self.text, fontSize: self.fontSize, compact: true)
                size = self.view.measure(height: self.height)
                self.view.frame = CGRect(origin: CGPoint(x: fallback.maxX - size.width + 3.0, y: fallback.minY - 3.0), size: size)
            }
        }
    }
}
