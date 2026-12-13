struct CountingDecoder {
    static var calls = 0
    func decode<T: Decodable>(_ type: T.Type, from data: Data) throws -> T {
        Self.calls += 1
        return try JSONDecoder().decode(type, from: data)
    }
}

private final class UIFont {
    struct Weight { let rawValue: CGFloat }
    let size: CGFloat
    let weight: CGFloat
    let italic: Bool
    init(_ size: CGFloat, _ weight: CGFloat, _ italic: Bool) {
        self.size = size
        self.weight = weight
        self.italic = italic
    }
}

private enum FontFixture {
    struct Tweak { let isDefault = true }
    static var state = (family: "Custom", tweak: Tweak())
    static func make(family: String, size: CGFloat, weight: UIFont.Weight, italic: Bool, tweak: Tweak) -> UIFont {
        UIFont(size, weight.rawValue, italic)
    }
}

private enum MPMediaLibrary {
    enum Status { case authorized, denied, notDetermined }
    static var status = Status.authorized
    static func authorizationStatus() -> Status { status }
    static func requestAuthorization(_ completion: (Status) -> Void) { preconditionFailure("Unexpected prompt") }
}

private final class MPMusicPlayerController: NSObject {
    static let systemMusicPlayer = MPMusicPlayerController()
    var subscriptions = 0
    func beginGeneratingPlaybackNotifications() { subscriptions += 1 }
    func endGeneratingPlaybackNotifications() { subscriptions -= 1 }
}

extension Notification.Name {
    static let MPMusicPlayerControllerNowPlayingItemDidChange = Notification.Name("Item")
    static let MPMusicPlayerControllerPlaybackStateDidChange = Notification.Name("Playback")
}

private final class AyuSpotify {
    static let didChange = Notification.Name("Change")
    var isActive = true, isAppleMusicEnabled = true, isEnabled = false, hasSession = false
    var remoteReconnectAttempted = false, isRemoteConnected = false
    var clientId = ""
    var backend: AyuSpotify?
    var appleMusicTimer: Timer?, pollTimer: Timer?
    var appleMusicObservers: [NSObjectProtocol] = []
    var appleMusicArtworkKey: String?
    var appleMusicState: Int?
    func refreshAppleMusic() { appleMusicState = (appleMusicState ?? 0) + 1 }
    func publishState() {}
    func startSession() { preconditionFailure() }
    func disconnect() { preconditionFailure() }
}

#if !canImport(CoreGraphics)
private struct CGAffineTransform: Equatable { let rotationAngle: CGFloat }
#else
import CoreGraphics
#endif

private struct CAFrameRateRange {
    let minimum: Float
    let maximum: Float
    let preferred: Float
}

private final class CALayer {
    enum Gravity { case resizeAspect }
    var contents: Int?
    var contentsScale: CGFloat = 1, zPosition: CGFloat = 0
    var contentsGravity = Gravity.resizeAspect
    var bounds = CGRect.zero
    var position = CGPoint.zero
    var opacity: Float = 0
    var writes = 0
    var transform: CGAffineTransform?
    func setAffineTransform(_ value: CGAffineTransform) { transform = value; writes += 1 }
    func removeFromSuperlayer() {}
    func addSublayer(_ layer: CALayer) {}
}

private final class Pile {
    var missing: CGFloat = 0
    var isTabBar = false, isInput = false
    var lastSurface: CGRect? = .zero, lastLocal: CGRect?
    var host: CALayer? = CALayer()
}

private final class AyuGramEffectsView {
    struct Image { let scale: CGFloat = 2; let cgImage: Int? = 1 }
    static func images(kind: Int32) -> [Image] { [Image(), Image()] }
    let layer = CALayer()
    var flakes: [AyuGramFlake] = [], flakeLayers: [CALayer] = []
    var flakeVariants: [Int] = [], flakeKinds: [Int32] = []
    var currentKind: Int32 = -1, currentSecond: Int32 = -1, currentCount = 0
    var needsRainTransform = false
    var particleDirection: AyuGramParticleDirection?
    var kindImages: [Int32: [Int]] = [:]
    var flakeScale: CGFloat = 1, time: CGFloat = 0
    var currentSize: Float = 1
    var piles: [Int: Pile] = [:]
}
