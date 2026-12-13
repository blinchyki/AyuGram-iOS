import Foundation

struct AyuProfileStickerGeometry {
    let bounds: CGRect
    let center: CGPoint
    let alpha: CGFloat
    let cornerRadius: CGFloat
    private let pageWidth: CGFloat

    var isHidden: Bool {
        return self.alpha < 0.01
    }

    init(pageWidth: CGFloat, aspect: CGFloat, offset: CGPoint, scale: CGFloat, alpha: CGFloat, hidden: Bool, designing: Bool, cornerRadius: CGFloat) {
        let aspect = max(0.3, min(3.0, aspect.isFinite && aspect > 0.0 ? aspect : 1.0))
        let width = pageWidth * 0.42 * scale
        let size = CGSize(width: floor(width), height: floor(width / aspect))
        let center = CGPoint(x: pageWidth * 0.5 + offset.x * pageWidth, y: pageWidth * 0.5 + offset.y * pageWidth)
        self.pageWidth = pageWidth
        self.bounds = CGRect(origin: .zero, size: size)
        self.center = center
        self.alpha = hidden ? (designing ? 0.25 : 0.0) : alpha
        self.cornerRadius = min(min(size.width, size.height) * 0.5, max(0.0, cornerRadius))
    }

    func extendingContentBottom(_ minimum: CGFloat) -> CGFloat {
        let bottom = self.center.y + self.bounds.midY
        guard !self.isHidden, !self.bounds.isEmpty, bottom > 0.0, self.center.x + self.bounds.midX > 0.0, self.center.x - self.bounds.midX < self.pageWidth else {
            return minimum
        }
        return max(minimum, ceil(bottom) + 8.0)
    }
}
