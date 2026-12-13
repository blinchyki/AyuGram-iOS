private typealias Dial = AyuGramDialGeometry

private func checkBearing() {
    let points = ["N", "E", "S", "W"]
    let routes = ["S → N", "SW → NE", "W → E", "NW → SE", "N → S", "NE → SW", "E → W", "SE → NW"]
    let axes: [CGPoint] = [.init(x: 0, y: -70), .init(x: 70, y: 0), .init(x: 0, y: 70), .init(x: -70, y: 0)]
    for (index, point) in axes.enumerated() {
        precondition(Dial.bearing(at: point, movingSource: false) == Double(index * 90))
    }
    for angle in 0 ..< 360 {
        let bearing = Double(angle)
        let target = Dial.vector(bearing, radius: 70)
        let source = Dial.vector(bearing + 180, radius: 70)
        precondition(Dial.bearing(at: target, movingSource: false) == bearing)
        precondition(Dial.bearing(at: source, movingSource: true) == bearing)
        precondition(Dial.route(angle, points: points) == routes[Int((bearing / 45).rounded()) % 8])
        precondition(Dial.adjusted(bearing, by: -15) == Double((angle + 345) % 360))
        precondition(Dial.adjusted(bearing, by: 15) == Double((angle + 15) % 360))
        var drag = Dial.Drag(at: source, direction: bearing, tailRadius: 70)
        precondition(drag.update(at: source, ended: false) == nil)
        precondition(drag.update(at: target, ended: false) == Double((angle + 180) % 360))
        precondition(drag.update(at: CGPoint(x: 0, y: 0), ended: false) == nil)
        precondition(drag.update(at: source, ended: true) == bearing)
        var tap = Dial.Drag(at: source, direction: bearing, tailRadius: 70)
        precondition(tap.update(at: source, ended: true) == Double((angle + 180) % 360))
    }
    precondition(Dial.adjusted(nil, by: 15) == 195 && Dial.adjusted(nil, by: -15) == 165)
    precondition(Dial.bearing(at: .init(x: CGFloat.nan, y: 70), movingSource: false) == nil)
    precondition(Dial.route(45, points: ["С", "В", "Ю", "З"]) == "ЮЗ → СВ")
    precondition(Dial.route(315, points: ["Пн", "Сх", "Пд", "Зх"]) == "ПдСх → ПнЗх")
}

private func checkStorage() {
    let suite = "AyuDialTests." + UUID().uuidString
    let defaults = UserDefaults(suiteName: suite)!
    defer { defaults.removePersistentDomain(forName: suite) }
    let legacy = Data(#"{"isVideo":false,"chatList":true,"conversations":true,"dim":0.6,"blur":0.2,"rowOpacity":0.65,"animateVideo":true,"particles":true,"particleAmount":2,"particleKind":4}"#.utf8)
    let key = "swiftgram.ayuGram.appearance.v1"
    defaults.set(legacy, forKey: key)
    let store = AyuGramAppearance(defaults: defaults)
    let original = store.effects
    precondition(original.particleDirection == nil && original.amount == 2 && original.kind == 4 && original.particles)
    for (input, expected) in [(-90.0, 270.0), (405.5, 45.5), (720.0, 0.0), (-Double.leastNonzeroMagnitude, 0.0)] {
        store.update { $0.particleDirection = input }
        precondition(store.settings.particleDirection == expected && store.effects.particleDirection == expected)
    }
    store.update { $0.particleDirection = 315 }
    precondition(AyuGramAppearance(defaults: defaults).effects.particleDirection == 315)
    store.reset(scope: .conversation)
    store.reset(scope: .chatList)
    precondition(store.effects.particleDirection == 315 && store.effects.amount == 2)
    store.update { $0.particleDirection = nil }
    precondition(store.effects == original)
    for invalid in [Double.nan, Double.infinity, -Double.infinity] {
        store.update { $0.particleDirection = invalid; $0.particles = false }
        precondition(store.effects.particleDirection == nil && !store.effects.particles)
    }
}

checkBearing()
checkStorage()
print("Particle dial: 360 bearings, both drag handles, taps, accessibility, persistence and legacy settings passed")
