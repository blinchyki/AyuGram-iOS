import Foundation

typealias Item = AyuGramProfileLayoutItem

func item(_ x: Double = 0, _ y: Double = 0, scale: Double = 1, hidden: Bool = false) -> Item {
    return Item(x: x, y: y, scale: scale, alpha: 1, hidden: hidden)
}

func design(_ items: [String: Item], preview: Bool = false) -> AyuProfileDesignInfo {
    return AyuProfileDesignInfo(layout: items, designing: preview, avatarScale: 1, titleScale: 1, stickers: [:])
}

func header(width: CGFloat, buttons: Int, server: Bool, playing: Bool = true, balance: Bool = true, music: Bool = true) -> ProfileHeaderLayout {
    var input = ProfileHeaderLayoutInput(width: width, rowCenterY: 85, sideInsetLeft: 0, sideInsetRight: 0, nameLineCount: 1, hasLevel: true, buttonCount: buttons, cardRowHeights: [64, 82])
    input.reservesButtonsBand = buttons > 0
    input.fixedRowSlots = true
    input.serverLineHeight = server ? 20 : 0
    input.leadingCardHeights = playing ? [88, 110] : [110]
    input.balancePillSize = balance ? CGSize(width: 123, height: 24) : .zero
    input.musicIslandWidth = music ? 187 : 0
    return profileHeaderLayout(input)
}

func flow(_ header: ProfileHeaderLayout, width: CGFloat, design: AyuProfileDesignInfo?, owner: Bool) -> AyuProfileCardLayout {
    let buttons = CGRect(x: 0, y: header.buttonFrames.first?.minY ?? 0, width: width, height: header.buttonFrames.isEmpty ? 0 : 73)
    return AyuProfileCardLayout(header: header, width: width, buttons: buttons, isMyProfile: owner, info: design)
}

func drawn(_ frame: CGRect, _ key: String, width: CGFloat, items: [String: Item]) -> CGRect {
    let pose = items[key] ?? .identity
    let size = CGSize(width: frame.width * CGFloat(pose.scale), height: frame.height * CGFloat(pose.scale))
    let y = frame.minY + CGFloat(pose.y) * width + (Item.cardElements.contains(key) ? 0 : (frame.height - size.height) / 2)
    return CGRect(x: frame.midX + CGFloat(pose.x) * width - size.width / 2, y: y, width: size.width, height: size.height)
}

let manual = [
    "avatar": item(-0.29, 0.125), "buttons": item(-0.27, -0.24, scale: 0.55),
    "music": item(0.25, -0.19), "balance": item(-0.30, 0.12),
    "nowplaying": item(0.18, -0.32, scale: 0.66), "channel": item(0, -0.16)
]
let preview = header(width: 393, buttons: 5, server: false)
let own = header(width: 393, buttons: 0, server: true)
precondition(preview.leadingCardFrames[0].minY - own.leadingCardFrames[0].minY == 49)
precondition(own.buttonFrames.isEmpty && own.serverLineCenterY != nil && preview.serverLineCenterY == nil)
let rawMusic = drawn(own.musicIslandFrame!, "music", width: 393, items: manual)
precondition(rawMusic.intersects(drawn(own.leadingCardFrames[0], "nowplaying", width: 393, items: manual)))
var sample = flow(preview, width: 393, design: design(manual, preview: true), owner: true)
precondition(sample.place(preview.leadingCardFrames[0], key: "nowplaying") == preview.leadingCardFrames[0])
precondition(sample.place(preview.leadingCardFrames[1], key: "channel").minY == preview.leadingCardFrames[0].minY)

var cases = 0
for width: CGFloat in [320, 375, 390, 393, 402, 430, 500, 768] {
    for owner in [true, false] {
        for buttons in [0, 4, 5] where owner || buttons > 0 {
            for server in [true, false] where owner || !server {
                for playing in [true, false] {
                    for balance in [true, false] {
                        for music in [true, false] {
                            let h = header(width: width, buttons: buttons, server: server, playing: playing, balance: balance, music: music)
                            var cards = flow(h, width: width, design: design(manual, preview: owner && buttons > 0), owner: owner)
                            let expected = header(width: width, buttons: 5, server: false)
                            precondition(h.leadingCardFrames[0].minY + cards.offset == expected.leadingCardFrames[0].minY)
                            var painted: [CGRect] = []
                            if let pill = h.musicIslandFrame { painted.append(drawn(pill, "music", width: width, items: manual)) }
                            if let pill = h.balancePillFrame { painted.append(drawn(pill, "balance", width: width, items: manual)) }
                            for (i, frame) in h.leadingCardFrames.enumerated() {
                                let key = i == 0 && playing ? "nowplaying" : "channel"
                                let visible = drawn(cards.place(frame, key: key), key, width: width, items: manual)
                                if key == "nowplaying" {
                                    continue
                                }
                                precondition(!painted.contains { $0.intersects(visible) })
                                painted.append(visible)
                            }
                            let info = cards.place(h.cardFrame!, key: "info")
                            precondition(!painted.contains { $0.intersects(info) })
                            precondition(cards.minimumBottom >= info.maxY + ProfileHeaderMetrics.contentBottomSpacing)
                            cases += 1
                        }
                    }
                }
            }
        }
    }
}

var unmodified = flow(own, width: 393, design: nil, owner: true)
precondition(unmodified.place(own.leadingCardFrames[0], key: "nowplaying") == own.leadingCardFrames[0])
precondition(unmodified.place(own.leadingCardFrames[1], key: "channel") == own.leadingCardFrames[1])
precondition(unmodified.offset == 0 && unmodified.minimumBottom == 0)
var onlySticker = flow(own, width: 393, design: design(["s1": item(0, 1)]), owner: true)
precondition(onlySticker.place(own.cardFrame!, key: "info") == own.cardFrame! && onlySticker.minimumBottom == 0)
var hidden = flow(preview, width: 393, design: design(["nowplaying": item(hidden: true)]), owner: false)
_ = hidden.place(preview.leadingCardFrames[0], key: "nowplaying")
precondition(hidden.place(preview.leadingCardFrames[1], key: "channel").minY == preview.leadingCardFrames[0].minY)
var scaled = flow(preview, width: 393, design: design(["nowplaying": item(scale: 0.5)]), owner: false)
_ = scaled.place(preview.leadingCardFrames[0], key: "nowplaying")
precondition(scaled.place(preview.leadingCardFrames[1], key: "channel").minY == preview.leadingCardFrames[1].minY - 44)
var sideways = flow(preview, width: 393, design: design(["nowplaying": item(0.001)]), owner: false)
let now = sideways.place(preview.leadingCardFrames[0], key: "nowplaying")
let channel = sideways.place(preview.leadingCardFrames[1], key: "channel")
precondition(now == preview.leadingCardFrames[0] && channel.minY == preview.leadingCardFrames[0].minY)
var floating = flow(preview, width: 393, design: design(["nowplaying": item(0, 1.0, scale: 0.5)]), owner: false)
let floated = floating.place(preview.leadingCardFrames[0], key: "nowplaying")
precondition(floating.minimumBottom == floated.minY + 393 + 44 + ProfileHeaderMetrics.contentBottomSpacing)
let band = CGRect(x: 8, y: 0, width: 377, height: 800)
for (avatarX, shift) in [(CGFloat(28), CGFloat(30)), (CGFloat(265), CGFloat(-30))] {
    let avatar = CGRect(x: avatarX, y: 130, width: 100, height: 100)
    let line = CGRect(x: 40, y: 190, width: 310, height: 20)
    let fit = AyuProfileCardLayout.fittedLine(line, anchorX: 210, offset: CGPoint(x: shift, y: 0), scale: 1, avatar: avatar, band: band)!
    let x = 210 + fit.x + (line.minX - 210) * fit.scale
    let result = CGRect(x: x, y: line.minY, width: line.width * fit.scale, height: line.height)
    precondition(!result.intersects(avatar) && band.insetBy(dx: -0.001, dy: 0).contains(result))
    precondition(AyuProfileCardLayout.fittedLine(line, anchorX: 210, offset: CGPoint(x: 0, y: 100), scale: 1, avatar: avatar, band: band) == nil)
}
precondition(ProfilePageCore().ayuHeaderLayoutSignature(design(manual)) != ProfilePageCore().ayuHeaderLayoutSignature(design(["music": item(0.3)])))
print("Header layout: \(cases) profile variants plus placement, clipping, visibility and fit checks passed")
