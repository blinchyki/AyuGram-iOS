private func testAppearance() throws {
    let suite = "AyuAppearanceCache." + UUID().uuidString
    let defaults = UserDefaults(suiteName: suite)!
    let key = "swiftgram.ayuGram.appearance.v1"
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(suite)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    defer {
        defaults.removePersistentDomain(forName: suite)
        try? FileManager.default.removeItem(at: directory)
    }
    let store = AyuGramAppearance(defaults: defaults, directory: directory)
    let file = directory.appendingPathComponent("list.jpg")
    var value = AyuGramAppearanceSettings()
    value.fileName = file.lastPathComponent
    value.wallpaper = .init(fileName: nil, isVideo: false, dim: 0.6, blur: 0.2, animateVideo: true)
    let data = try JSONEncoder().encode(value)
    defaults.set(data, forKey: key)
    precondition(!store.showsChatList)
    try Data([1]).write(to: file)
    for _ in 0 ..< 100 {
        precondition(store.showsChatList && !store.showsConversations)
    }
    try FileManager.default.removeItem(at: file)
    precondition(!store.showsChatList && CountingDecoder.calls == 1)
    defaults.set(Data([0]), forKey: key)
    precondition(store.settings == AyuGramAppearanceSettings())
    defaults.set(data, forKey: key)
    precondition(store.settings == value)
    defaults.removeObject(forKey: key)
    precondition(store.settings == AyuGramAppearanceSettings())
    DispatchQueue.concurrentPerform(iterations: 128) { _ in
        store.update { $0.particleAmount = ($0.particleAmount ?? 0) + 1 }
        precondition(store.settings.particleAmount != nil)
    }
    precondition(store.settings.particleAmount == 128)
}

private func testFonts() {
    let rows: [(CGFloat, CGFloat, Bool)] = [(17, 0.3, false), (16, 0, false), (13, 0, false)]
    var fonts: [UIFont] = []
    for _ in 0 ..< 100 {
        for (size, weight, italic) in rows {
            fonts.append(FontFixture.font(size: size, weight: .init(rawValue: weight), italic: italic)!)
        }
    }
    precondition(Set(fonts.map(ObjectIdentifier.init)).count == 3)
    DispatchQueue.concurrentPerform(iterations: 2048) { i in
        let size = CGFloat(i % 151) + 0.25
        let weight = CGFloat(i % 7) / 10
        let italic = i.isMultiple(of: 2)
        let font = FontFixture.font(size: size, weight: .init(rawValue: weight), italic: italic)!
        precondition(font.size == size && font.weight == weight && font.italic == italic)
    }
    FontFixture.state.family = ""
    precondition(FontFixture.font(size: 17, weight: .init(rawValue: 0.3)) == nil)
}

extension AyuSpotify {
    func testPolling() {
        let player = MPMusicPlayerController.systemMusicPlayer
        startAppleMusic()
        let first = appleMusicTimer!
        precondition(first.timeInterval == 1.5 && first.isValid && player.subscriptions == 1)
        applicationWillResignActive()
        precondition(!first.isValid && appleMusicTimer == nil && player.subscriptions == 1)
        startAppleMusic()
        precondition(appleMusicTimer == nil)
        applicationDidBecomeActive()
        let second = appleMusicTimer!
        let previous = appleMusicState!
        applicationDidBecomeActive()
        precondition(second === appleMusicTimer && appleMusicState == previous + 1)
        precondition(player.subscriptions == 1 && appleMusicObservers.count == 2)
        applicationWillResignActive()
        MPMediaLibrary.status = .denied
        applicationDidBecomeActive()
        precondition(appleMusicTimer == nil && appleMusicState == nil && player.subscriptions == 0)
        MPMediaLibrary.status = .notDetermined
        applicationDidBecomeActive()
        precondition(appleMusicTimer == nil)
        MPMediaLibrary.status = .authorized
        applicationDidBecomeActive()
        let last = appleMusicTimer!
        isAppleMusicEnabled = false
        startAppleMusic()
        precondition(!last.isValid && appleMusicTimer == nil && player.subscriptions == 0)
    }
}

extension AyuGramEffectsView {
    func testEffects() {
        let size = CGSize(width: 390, height: 844)
        for kind: Int32 in 0 ... 5 {
            for second: Int32 in -1 ... 5 where second != kind {
                let kinds = second == -1 ? [kind] : [kind, second]
                let count = Self.flakeCount(kind: kind, amount: 1.25)
                let expected = (0 ..< count).compactMap { index -> Int32? in
                    let item = kinds[index % kinds.count]
                    let limit = max(3, Self.flakeCount(kind: item, amount: 1.25) / kinds.count)
                    return index / kinds.count < limit ? item : nil
                }
                rebuildFlakes(kind: kind, second: second, count: count, amount: 1.25, size: size)
                precondition(flakeKinds == expected && flakeLayers.count == expected.count)
                frame(dt: 1 / 60, size: size)
                for i in flakes.indices where flakeKinds[i] == 5 {
                    precondition(flakeLayers[i].transform == CGAffineTransform(rotationAngle: -0.12))
                }
            }
        }
        rebuildFlakes(kind: 5, second: -1, count: 700, amount: 10, size: size)
        for _ in 0 ..< 120 { frame(dt: 1 / 60, size: size) }
        precondition(flakeLayers.count == 700 && flakeLayers.allSatisfy { $0.writes == 1 })
        let retained = flakeLayers[0]
        for _ in 0 ..< 3 {
            setParticleDirection(90)
            frame(dt: 1 / 60, size: size)
        }
        precondition(retained === flakeLayers[0] && flakeLayers.allSatisfy { $0.writes == 2 && $0.transform == CGAffineTransform(rotationAngle: -.pi / 2.0) })
        setParticleDirection(nil)
        frame(dt: 1 / 60, size: size)
        precondition(flakeLayers.allSatisfy { $0.writes == 3 && $0.transform == CGAffineTransform(rotationAngle: -0.12) })
        let surface = AyuGramSurface(key: 1, rect: .zero, isTabBar: false)
        let pile = Pile()
        piles[1] = pile
        precondition(displaySurfaces([surface]).count == 1)
        pile.missing = 0.6
        precondition(displaySurfaces([]).map(\.key) == [1])
        pile.missing = 0
        precondition(displaySurfaces([surface]).count == 1)
    }

    func testDirections() {
        let size = CGSize(width: 390, height: 844)
        let origin = CGPoint(x: 195, y: 422)
        let directions: [(Double, CGFloat, CGFloat)] = [
            (0, 0, -1), (90, 1, 0), (180, 0, 1), (270, -1, 0),
            (45, sqrt(0.5), -sqrt(0.5)), (135, sqrt(0.5), sqrt(0.5)),
            (225, -sqrt(0.5), sqrt(0.5)), (315, -sqrt(0.5), -sqrt(0.5))
        ]
        let steps: [CGFloat] = Array(repeating: 1 / 60, count: 30) + Array(repeating: 1 / 30, count: 15)
        for kind: Int32 in 0 ... 5 {
            rebuildFlakes(kind: kind, second: -1, count: 1, amount: 1, size: size)
            for (bearing, x, y) in directions {
                setParticleDirection(bearing)
                flakes[0] = AyuGramFlake(x: origin.x, y: origin.y, speed: 42, size: 8, swayAmplitude: 30, swayFrequency: 0.5, phase: 0.2, rotation: 0, spin: 0, alpha: 1, twinkle: 0, lastSway: 0)
                for dt in steps { frame(dt: dt, size: size) }
                let dx = flakes[0].x - origin.x
                let dy = flakes[0].y - origin.y
                let advance = dx * x + dy * y
                let sideways = abs(dx * y - dy * x)
                precondition(abs(advance - 42) < (kind == 0 ? 5.1 : 0.00001))
                precondition(sideways < (kind == 5 ? 0.00001 : advance * 0.35 + 0.00001))
                for landed in [false, true] {
                    flakes[0].x = origin.x + (landed ? 0 : 1000 * x)
                    flakes[0].y = origin.y + (landed ? 0 : 1000 * y)
                    frame(dt: 1 / 60, size: size, landed: landed)
                    let flake = flakes[0]
                    precondition(!flake.hasExited(size, directed: true))
                    let fromSide = (x > 0 && flake.x < 0) || (x < 0 && flake.x > size.width)
                    let fromEnd = (y > 0 && flake.y < 0) || (y < 0 && flake.y > size.height)
                    precondition(fromSide || fromEnd)
                }
            }
        }
        precondition(AyuGramParticleDirection(nil) == nil && AyuGramParticleDirection(.nan) == nil)
        for bearing in 0 ..< 360 {
            let direction = AyuGramParticleDirection(Double(bearing))!
            for fraction: CGFloat in [0, 0.25, 0.5, 0.75, 1] {
                let entry = direction.entry(size: size, padding: 10, fraction: fraction)
                let side = abs(direction.x) > 0 && entry.x == (direction.x > 0 ? -10 : size.width + 10)
                let end = abs(direction.y) > 0 && entry.y == (direction.y > 0 ? -10 : size.height + 10)
                precondition(side != end)
                precondition(side ? (-0.00001 ... size.height + 0.00001).contains(entry.y) : (-0.00001 ... size.width + 0.00001).contains(entry.x))
            }
        }
    }
}

private func testParticleTiming() {
    for (cap, expected) in [(120, 60), (90, 60), (60, 60), (45, 45), (30, 30), (20, 20)] {
        let range = AyuGramParticleTiming.range(maximum: cap, lowPower: false)
        precondition(range.minimum <= range.maximum && range.maximum == Float(expected) && range.preferred == range.maximum)
        let low = AyuGramParticleTiming.range(maximum: cap, lowPower: true)
        precondition(low.maximum == Float(min(cap, 30)))
    }
    var clock = AyuGramParticleTiming()
    var time: TimeInterval = 10
    for fps: Double in [30, 60, 60, 45, 30, 60] {
        let step = 1.0 / fps
        let dt = clock.delta(timestamp: time, target: time + step)
        precondition(abs(dt - CGFloat(step)) < 0.000001)
        time += step
        precondition(clock.delta(timestamp: time, target: time) == 0)
        precondition(clock.delta(timestamp: time, target: time - 1) == 0)
    }
    precondition(clock.delta(timestamp: time, target: time + 10) == 0.1)
}

try testAppearance()
testFonts()
private let musicFixture = AyuSpotify()
musicFixture.testPolling()
AyuGramEffectsView().testEffects()
AyuGramEffectsView().testDirections()
testParticleTiming()
print("Appearance snapshots, custom fonts, Apple Music polling, particle updates, direction and pacing passed")
