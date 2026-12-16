import Foundation

public final class AyuGramBioChoice {
    public static let shared = AyuGramBioChoice()
    public static let didChange = Notification.Name("AyuGram.BioChoice.didChange")

    private let lock = NSLock()
    private var telegramPeers = Set<Int64>()

    private init() {
    }

    public func showsTelegram(rawId: Int64) -> Bool {
        self.lock.lock()
        defer {
            self.lock.unlock()
        }
        return self.telegramPeers.contains(rawId)
    }

    public func toggle(rawId: Int64) {
        self.lock.lock()
        if self.telegramPeers.contains(rawId) {
            self.telegramPeers.remove(rawId)
        } else {
            self.telegramPeers.insert(rawId)
        }
        self.lock.unlock()
        NotificationCenter.default.post(name: AyuGramBioChoice.didChange, object: nil, userInfo: ["peerIds": [rawId]])
    }

    public func resolve(rawId: Int64, ayuBio: String?, telegramBio: String?) -> (text: String?, ayuShown: Bool, canSwitch: Bool) {
        let ayu = ayuBio.flatMap { $0.isEmpty ? nil : $0 }
        let telegram = telegramBio.flatMap { $0.isEmpty ? nil : $0 }
        guard let ayu else {
            return (telegram, false, false)
        }
        guard let telegram, telegram != ayu else {
            return (ayu, true, false)
        }
        if self.showsTelegram(rawId: rawId) {
            return (telegram, false, true)
        }
        return (ayu, true, true)
    }
}
