import Foundation

public enum AyuLoudVerdict: Equatable {
    case normal
    case loudStart
    case loud
}

struct AyuLoudnessAccumulator {
    static let maxSeconds: Double = 120.0
    private static let windowsPerSecond = 20
    private static let startWindows = 50

    private struct Window {
        let power: Double
        let clipped: Bool
    }

    private var windowSize = 2400
    private var sum = 0.0
    private var rightSum = 0.0
    private var sumSquares = 0.0
    private var clipped = 0
    private var count = 0
    private var windows: [Window] = []

    mutating func configure(sampleRate: Double) {
        self = Self()
        self.windowSize = max(1, Int((sampleRate / Double(Self.windowsPerSecond)).rounded()))
    }

    var isFull: Bool {
        return self.windows.count >= Self.windowsPerSecond * Int(Self.maxSeconds)
    }

    var hasSamples: Bool {
        return !self.windows.isEmpty
    }

    mutating func consume(_ samples: UnsafeBufferPointer<Int16>, count: Int, channels: Int = 1) {
        guard !self.isFull, count > 0, channels == 1 || channels == 2 else {
            return
        }
        for index in 0 ..< min(count, samples.count / channels) {
            let value = Double(samples[index * channels]) / 32768.0
            self.sum += value
            self.sumSquares += value * value
            if abs(value) >= 0.995 {
                self.clipped += 1
            }
            if channels == 2 {
                let right = Double(samples[index * channels + 1]) / 32768.0
                self.rightSum += right
                self.sumSquares += right * right
                if abs(right) >= 0.995 {
                    self.clipped += 1
                }
            }
            self.count += 1
            if self.count == self.windowSize {
                let mean = self.sum / Double(self.windowSize)
                let rightMean = self.rightSum / Double(self.windowSize)
                let power = max(0.0, (self.sumSquares / Double(self.windowSize) - mean * mean - rightMean * rightMean) / Double(channels))
                self.windows.append(Window(power: power, clipped: self.clipped * 10 >= self.windowSize * channels))
                self.sum = 0.0
                self.rightSum = 0.0
                self.sumSquares = 0.0
                self.count = 0
                self.clipped = 0
                if self.isFull {
                    break
                }
            }
        }
    }

    private func sustained(span: Int, limit: Int, thresholdDB: Double, requireClipping: Bool = false) -> Bool {
        let threshold = pow(10.0, thresholdDB / 10.0)
        let floorPower = pow(10.0, (thresholdDB - 1.5) / 10.0)
        func qualifies(_ window: Window) -> Int {
            return window.power >= floorPower && (!requireClipping || window.clipped) ? 1 : 0
        }
        var sum = 0.0
        var high = 0
        for index in 0 ..< min(self.windows.count, limit) {
            sum += self.windows[index].power
            high += qualifies(self.windows[index])
            if index >= span {
                sum -= self.windows[index - span].power
                high -= qualifies(self.windows[index - span])
            }
            if index + 1 >= span, high * 5 >= span * 4, sum >= threshold * Double(span) {
                return true
            }
        }
        return false
    }

    func verdict() -> AyuLoudVerdict {
        if self.sustained(span: 10, limit: Self.startWindows, thresholdDB: -4.0) {
            return .loudStart
        }
        if self.sustained(span: 30, limit: self.windows.count, thresholdDB: -5.0)
            || self.sustained(span: 16, limit: self.windows.count, thresholdDB: -7.0, requireClipping: true) {
            return .loud
        }
        return .normal
    }
}
