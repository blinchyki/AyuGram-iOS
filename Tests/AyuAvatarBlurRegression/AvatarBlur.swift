import Foundation

@main
enum AvatarBlurRegression {
    static func main() throws {
        let old = Data(#"{"avatar":1,"title":1,"list":"none","opacity":0.55,"blur":0}"#.utf8)
        var style = try JSONDecoder().decode(AyuGramProfileStyle.self, from: old)
        precondition(style.isStandard && !style.usesAvatarBlur && style.jsonObject["blurFromAvatar"] == nil)
        style.usesAvatarBlur = true
        precondition(!style.isStandard)
        let patch = AyuGramProfilePatch(style: .set(style)).jsonObject
        precondition(patch["background"] == nil && patch.count == 1)
        precondition(AyuGramProfileStyle.from(json: patch["style"]) == style)
        let encoded = try JSONEncoder().encode(style)
        let decoded = try JSONDecoder().decode(AyuGramProfileStyle.self, from: encoded)
        precondition(decoded == style)
        style.usesAvatarBlur = false
        precondition(style.isStandard && style.jsonObject["blurFromAvatar"] == nil)
        precondition(AyuGramProfileStyle.from(json: ["blurFromAvatar": false]) == nil)
        precondition(AyuGramProfileStyle.from(json: ["blurFromAvatar": "true"]) == nil)

        for mode in [AyuGramProfileListMode.none, .extend, .ambient, .gradient, .media] {
            var saved = style
            saved.list = mode
            saved.blur = 0.7
            saved.layout = AyuGramProfileDesigner.presets[1].layout
            saved.top = AyuGramProfileGradient(colors: [0x456789, 0xff3300], stops: [0, 1], angle: 45, opacity: 1)
            var draft = saved
            draft.usesAvatarBlur = true
            let expected: AyuGramProfileListMode = mode == .extend || mode == .ambient ? .none : mode
            precondition(draft.effectiveListMode == expected && draft.list == mode)
            precondition(AyuGramProfileStyle.from(json: draft.jsonObject) == draft)
            draft.usesAvatarBlur = false
            precondition(draft == saved && draft.effectiveListMode == mode)
        }

        let designer = AyuGramProfileDesigner.shared
        let relay = AyuGramProfileRelay.shared
        let id: Int64 = 987654321001
        let url = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent(UUID().uuidString)
        let listURL = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent(UUID().uuidString)
        for video in [false, true] {
            relay.setPreview(rawId: id, url: url, isVideo: video)
            relay.setListPreview(rawId: id, url: listURL, isVideo: !video)
            designer.begin(peerId: id, layout: [:])
            precondition(!designer.hasChanges && !designer.blurFromAvatar)
            designer.setBlurFromAvatar(true)
            precondition(designer.hasChanges && relay.entry(rawId: id)?.style?.usesAvatarBlur == true)
            precondition(relay.entry(rawId: id + 1)?.style?.usesAvatarBlur != true)
            precondition(relay.localMedia(rawId: id) == nil)
            precondition(relay.localListMedia(rawId: id)?.url == listURL)
            designer.setBlurFromAvatar(false)
            precondition(!designer.hasChanges && relay.localMedia(rawId: id)?.url == url)
            precondition(relay.localMedia(rawId: id)?.isVideo == video)
            designer.setBlurFromAvatar(true)
            designer.end()
            precondition(relay.entry(rawId: id)?.style?.usesAvatarBlur != true && relay.localMedia(rawId: id)?.url == url)
            relay.clearPreview(rawId: id)
            relay.clearListPreview(rawId: id)
        }
        designer.begin(peerId: id, layout: [:], blurFromAvatar: true)
        designer.resetAll()
        precondition(designer.hasChanges && !designer.blurFromAvatar)
        designer.revert()
        precondition(!designer.hasChanges && designer.blurFromAvatar && relay.localMedia(rawId: id) == nil)
        designer.end()
        print("Avatar blur: style, cache, list modes, preview isolation, restore and cancel passed")
    }
}
