import Foundation
import ProfileModel
import SGSimpleSettings

struct AyuProfileCardLayout {
    private let width: CGFloat
    private let items: [String: AyuGramProfileLayoutItem]
    private let designing: Bool
    private var occupied: [CGRect] = []
    private var floatingFrames: [CGRect] = []
    private(set) var buttonShift: CGFloat = 0.0
    private(set) var offset: CGFloat = 0.0
    private(set) var firstCardMinY: CGFloat?

    init(header: ProfileHeaderLayout, width: CGFloat, buttons: CGRect, isMyProfile: Bool, info: AyuProfileDesignInfo?) {
        self.width = width
        let layout = info?.layout ?? [:]
        self.items = layout.keys.contains(where: { Self.geometryKeys.contains($0) }) ? layout : [:]
        self.designing = info?.designing == true
        guard !self.items.isEmpty else {
            return
        }

        if ["balance", "music", "nowplaying", "channel", "info", "sections"].contains(where: { self.isMoved($0) && self.isVisible($0) }) {
            self.buttonShift = -header.serverLineInset
            if header.balancePillFrame == nil && self.isMoved("balance") && self.isVisible("balance") {
                self.buttonShift += ProfileMusicIslandMetrics.push
            }
            if header.musicIslandFrame == nil && self.isMoved("music") && self.isVisible("music") {
                self.buttonShift += ProfileMusicIslandMetrics.push
            }
            self.offset = self.buttonShift
            if isMyProfile && header.buttonFrames.isEmpty {
                self.offset += ProfileHeaderMetrics.buttonsBand
            }
        }
        for (key, frame) in [("balance", header.balancePillFrame), ("music", header.musicIslandFrame)] {
            if let frame, self.isVisible(key) {
                self.occupied.append(self.transformed(frame, key: key))
            }
        }
        if let first = header.buttonFrames.first, let last = header.buttonFrames.last, self.isVisible("buttons") {
            let band = buttons.offsetBy(dx: 0.0, dy: self.buttonShift)
            let inset = max(0.0, (header.buttonColumnWidth - first.width) / 2.0)
            let columns = CGRect(x: first.minX - inset, y: band.minY, width: last.maxX - first.minX + 2.0 * inset, height: band.height)
            let visible = self.transformed(columns, key: "buttons", pivot: band.midX)
            let clearance = self.clearance(for: visible)
            self.buttonShift += clearance
            self.occupied.append(visible.offsetBy(dx: 0.0, dy: clearance))
        }
        if self.isVisible("avatar") {
            self.occupied.append(self.transformed(header.avatarFrame, key: "avatar"))
        }
    }

    static let geometryKeys = ["avatar", "server", "balance", "music", "buttons", "nowplaying", "channel", "info", "sections"]

    private func isMoved(_ key: String) -> Bool {
        guard let item = self.items[key] else {
            return false
        }
        return item.x != 0.0 || item.y != 0.0
    }

    private func isVisible(_ key: String) -> Bool {
        guard let item = self.items[key] else {
            return true
        }
        return item.hidden ? self.designing : item.alpha > 0.01
    }

    private func transformed(_ frame: CGRect, key: String, pivot: CGFloat? = nil, topAligned: Bool = false) -> CGRect {
        guard let item = self.items[key] else {
            return frame
        }
        let scale = CGFloat(item.scale)
        let x = (pivot ?? frame.midX) - frame.minX
        let y = topAligned ? 0.0 : frame.height / 2.0
        return CGRect(
            x: frame.minX + CGFloat(item.x) * self.width + x * (1.0 - scale),
            y: frame.minY + CGFloat(item.y) * self.width + y * (1.0 - scale),
            width: frame.width * scale, height: frame.height * scale
        )
    }

    private func clearance(for frame: CGRect) -> CGFloat {
        var target = frame
        for rect in self.occupied.sorted(by: { $0.minY < $1.minY }) {
            if target.minX < rect.maxX && target.maxX > rect.minX && target.minY < rect.maxY && target.maxY > rect.minY {
                target.origin.y = rect.maxY + 4.0
            }
        }
        return target.minY - frame.minY
    }

    mutating func place(_ frame: CGRect, key: String) -> CGRect {
        let base = frame.offsetBy(dx: 0.0, dy: self.offset)
        guard !self.items.isEmpty, frame.height > 1.0 else {
            return base
        }
        let floating = key == "nowplaying" && self.isMoved(key)
        if floating || (self.items[key]?.hidden == true && !self.designing) {
            self.offset -= frame.height + ProfileHeaderMetrics.cardSpacing
        } else if let item = self.items[key] {
            self.offset += frame.height * (CGFloat(item.scale) - 1.0)
        }
        guard self.isVisible(key) else {
            return base
        }
        if floating {
            self.floatingFrames.append(self.transformed(base, key: key, topAligned: true))
            return base
        }
        let visible = self.transformed(base, key: key, topAligned: true)
        let clearance = self.clearance(for: visible)
        self.occupied.append(visible.offsetBy(dx: 0.0, dy: clearance))
        self.offset += clearance
        let placed = base.offsetBy(dx: 0.0, dy: clearance)
        if self.firstCardMinY == nil && self.items[key]?.hidden != true {
            self.firstCardMinY = placed.minY
        }
        return placed
    }

    var minimumBottom: CGFloat {
        return (self.occupied + self.floatingFrames).reduce(0.0) { max($0, $1.maxY + ProfileHeaderMetrics.contentBottomSpacing) }
    }

    static func fittedLine(_ line: CGRect, anchorX: CGFloat, offset: CGPoint, scale: CGFloat, avatar: CGRect, band: CGRect) -> (x: CGFloat, scale: CGFloat)? {
        guard line.width > 0.0, scale > 0.0 else {
            return nil
        }
        let target = CGRect(
            x: anchorX + offset.x + (line.minX - anchorX) * scale,
            y: line.midY + offset.y - line.height * scale / 2.0,
            width: line.width * scale, height: line.height * scale
        )
        guard target.minY < avatar.maxY, target.maxY > avatar.minY,
            target.intersects(avatar) || target.minX < band.minX || target.maxX > band.maxX else {
            return nil
        }
        let onLeft = avatar.midX < band.midX
        let lower = onLeft ? max(band.minX, avatar.maxX + 4.0) : band.minX
        let upper = onLeft ? band.maxX : min(band.maxX, avatar.minX - 4.0)
        guard upper - lower >= 40.0 else {
            return nil
        }
        let fittedScale = min(scale, (upper - lower) / line.width)
        let left = lower + (anchorX - line.minX) * fittedScale
        let right = upper - (line.maxX - anchorX) * fittedScale
        return (max(left, min(right, anchorX + offset.x)) - anchorX, fittedScale)
    }
}

extension ProfilePageCore {
    func ayuHeaderLayoutSignature(_ info: AyuProfileDesignInfo) -> String {
        return AyuProfileCardLayout.geometryKeys.compactMap { key -> String? in
            guard let item = info.layout[key] else {
                return nil
            }
            return "\(key):\(item.x):\(item.y):\(item.scale):\(item.hidden):\(item.alpha > 0.01)"
        }.joined(separator: ",")
    }
}
