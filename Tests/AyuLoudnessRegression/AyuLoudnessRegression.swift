import Foundation

@main
enum AyuLoudnessRegression {
    static func run(sampleRate: Double, seconds: Double, chunk: Int, amplitude: (Double) -> Double) -> AyuLoudVerdict {
        var accumulator = AyuLoudnessAccumulator()
        accumulator.configure(sampleRate: sampleRate)
        let length = Int(seconds * sampleRate)
        for start in stride(from: 0, to: length, by: chunk) {
            let end = min(start + chunk, length)
            let samples: [Int16] = (start..<end).map { i in
                let x = amplitude(Double(i) / sampleRate)
                return Int16((max(-1, min(1, x)) * 32767).rounded())
            }
            samples.withUnsafeBufferPointer { p in accumulator.consume(p, count: p.count) }
        }
        return accumulator.verdict()
    }

    static func stereo(first: Double, second: Double, rightGain: Double) -> AyuLoudVerdict {
        var accumulator = AyuLoudnessAccumulator()
        accumulator.configure(sampleRate: 48000)
        var samples: [Int16] = []
        for i in 0 ..< 960 {
            let amplitude = i < 480 ? first : second
            let value = 32767.0 * amplitude * sin(2.0 * .pi * 1000.0 * Double(i) / 48000.0)
            samples.append(Int16(value))
            samples.append(Int16(value * rightGain))
        }
        for _ in 0 ..< 100 {
            samples.withUnsafeBufferPointer { p in accumulator.consume(p, count: 960, channels: 2) }
        }
        return accumulator.verdict()
    }

    static func main() {
        let tone = { (t: Double) -> Double in sin(2.0 * .pi * 997.0 * t) }
        let cases: [(String, Double, (Double) -> Double, AyuLoudVerdict)] = [
            ("silence", 5, { _ in 0 }, .normal),
            ("ordinary variable audio", 6, { t in (0.24 + 0.11 * sin(19 * t)) * tone(t) }, .normal),
            ("moderately loud steady", 6, { t in 0.46 * tone(t) }, .normal),
            ("short spikes", 6, { t in (t < 0.12 || (t > 2 && t < 2.12) ? 1.35 : 0.16) * tone(t) }, .normal),
            ("trimmed click", 0.18, { t in 1.6 * tone(t) }, .normal),
            ("sustained loud", 6, { t in 0.95 * tone(t) }, .loudStart),
            ("clipped start", 6, { t in (t < 1.7 ? 1.6 : 0.16) * tone(t) }, .loudStart),
            ("clipped sustained", 6, { t in 1.6 * tone(t) }, .loudStart),
            ("delayed sustained loudness", 8, { t in (t >= 4.0 && t < 6.5 ? 0.92 : 0.16) * tone(t) }, .loud)
        ]
        var failures = 0
        for rate in [16000.0, 48000.0] {
            for (name, len, sample, expect) in cases {
                let x = run(sampleRate: rate, seconds: len, chunk: 263, amplitude: sample)
                let y = run(sampleRate: rate, seconds: len, chunk: 4096, amplitude: sample)
                let pass = x == expect && x == y
                failures += pass ? 0 : 1
                print("\(pass ? "PASS" : "FAIL") \(Int(rate)) \(name): \(x), \(y)")
            }
        }
        let stereoCases: [(String, Double, Double, Double, AyuLoudVerdict)] = [
            ("short peaks", 0.99, 0.0, 1.0, .normal),
            ("loud second half", 0.6, 0.99, 1.0, .loud),
            ("opposite phase", 0.99, 0.99, -1.0, .loudStart),
            ("single loud channel", 0.99, 0.99, 0.0, .normal)
        ]
        for (name, first, second, gain, expected) in stereoCases {
            let verdict = stereo(first: first, second: second, rightGain: gain)
            let pass = verdict == expected
            failures += pass ? 0 : 1
            print("\(pass ? "PASS" : "FAIL") stereo \(name): \(verdict)")
        }
        exit(failures == 0 ? 0 : 1)
    }
}
