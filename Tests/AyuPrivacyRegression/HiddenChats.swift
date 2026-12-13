import Foundation

@main
enum HiddenChatTests {
    static func main() {
        let suite = "ayugram.tests." + UUID().uuidString
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let chats = AyuGramHiddenChats(defaults: defaults)
        let first = chats.addPhrase("Slate blue")!
        precondition(chats.hide(peerId: 1, under: .revealed(first), wasMuted: false))
        precondition(chats.isHidden(1) && !chats.isRevealing)
        precondition(!chats.hide(peerId: 2, under: .revealed(first), wasMuted: true))
        precondition(chats.hide(peerId: 2, under: .phrase("SLATE BLUE "), wasMuted: true))
        let second = chats.addPhrase("Sea green")!
        precondition(!chats.hide(peerId: 1, under: .revealed(second), wasMuted: true))
        precondition(chats.phraseId(for: 1) == first && !chats.wasMutedBefore(peerId: 1))
        precondition(chats.hide(peerId: 3, under: .revealed(second), wasMuted: true))
        precondition(chats.reveal(matching: "slate blue"))
        precondition(chats.hiddenPeerIds == [3])
        let reopened = AyuGramHiddenChats(defaults: defaults)
        precondition(reopened.hiddenPeerIds == [1, 2, 3])
        chats.concealAll()
        precondition(chats.unhide(peerId: 1) == nil)
        precondition(!chats.reveal(matching: "Another phrase"))
        precondition(chats.removePhrase(matching: "Another phrase") == nil)
        precondition(chats.hiddenPeerIds == [1, 2, 3])
        precondition(chats.removePhrase(matching: "slate blue") == [1])
        precondition(chats.hiddenPeerIds == [3] && chats.phrases.count == 1)
        precondition(chats.reveal(matching: "Sea green"))
        precondition(chats.unhide(peerId: 3) == true)
        precondition(chats.phraseId(for: 3) == nil)
        precondition(chats.hide(peerId: 4, under: .revealed(second), wasMuted: false))
        precondition(chats.reveal(matching: "Sea green"))
        precondition(chats.unhide(peerId: 4) == false)
        precondition(AyuGramHiddenChats(defaults: defaults).hiddenPeerIds.isEmpty)
        print("Hidden chat concealment, persistence, phrase isolation and mute restoration passed")
    }
}
