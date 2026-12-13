import Foundation
import XCTest

final class AyuProfileStickerGeometryTests: XCTestCase {
    private func sticker(width: CGFloat = 400.0, aspect: CGFloat = 0.75, x: CGFloat = 0.1, y: CGFloat = 2.0, scale: CGFloat = 0.5, alpha: CGFloat = 1.0, hidden: Bool = false, designing: Bool = false, radius: CGFloat = 16.0) -> AyuProfileStickerGeometry {
        return AyuProfileStickerGeometry(pageWidth: width, aspect: aspect, offset: CGPoint(x: x, y: y), scale: scale, alpha: alpha, hidden: hidden, designing: designing, cornerRadius: radius)
    }

    func testDifferentRowHeightsLeaveTheSameStickerCoordinatesAndClearTheTabs() {
        for designing in [true, false] {
            let view = self.sticker(designing: designing)
            XCTAssertEqual(view.center, CGPoint(x: 240.0, y: 1000.0))
            XCTAssertEqual(view.bounds.size, CGSize(width: 84.0, height: 112.0))
            for baseline in [990.0, 1040.0, 1056.0] as [CGFloat] {
                XCTAssertEqual(view.extendingContentBottom(baseline), 1064.0)
            }
            XCTAssertEqual(view.extendingContentBottom(1100.0), 1100.0)
        }
    }

    func testLowestVisibleStickerWinsInEitherOrder() {
        let upper = self.sticker(y: 1.5)
        let lower = self.sticker(y: 2.1)
        let expected = lower.extendingContentBottom(790.0)
        XCTAssertGreaterThan(expected, lower.center.y + lower.bounds.midY)
        XCTAssertEqual(upper.extendingContentBottom(expected), expected)
        XCTAssertEqual(lower.extendingContentBottom(upper.extendingContentBottom(790.0)), expected)
    }

    func testInvisibleStickersDoNotReserveSpace() {
        for view in [self.sticker(hidden: true), self.sticker(alpha: 0.009), self.sticker(x: 0.6, scale: 0.3), self.sticker(x: -0.6, scale: 0.3), self.sticker(y: -1.5)] {
            XCTAssertEqual(view.extendingContentBottom(900.0), 900.0)
        }
        XCTAssertEqual(self.sticker(alpha: 0.01).extendingContentBottom(900.0), 1064.0)
        let preview = self.sticker(hidden: true, designing: true)
        XCTAssertEqual(preview.alpha, 0.25)
        XCTAssertEqual(preview.extendingContentBottom(900.0), 1064.0)
    }

    func testRotationAndAspectFallbackUseTheRenderedBounds() {
        for width in [320.0, 393.0, 430.0, 768.0] as [CGFloat] {
            for aspect in [CGFloat.nan, 0.0, 0.15, 1.0, 5.0] {
                let view = self.sticker(width: width, aspect: aspect, y: 2.11, scale: 1.3)
                let end = view.extendingContentBottom(100.0)
                XCTAssertEqual(end, ceil(view.center.y + view.bounds.height * 0.5) + 8.0)
                if !aspect.isFinite || aspect <= 0.0 {
                    XCTAssertEqual(view.bounds.width, view.bounds.height)
                }
            }
        }
    }

    func testRadiusChangesOnlyClippingAndFitsBothPortraitAndLandscape() {
        XCTAssertEqual(self.sticker().cornerRadius, 16.0)
        XCTAssertEqual(self.sticker(radius: 0.0).cornerRadius, 0.0)
        XCTAssertEqual(self.sticker(radius: 64.0).cornerRadius, 42.0)
        XCTAssertEqual(self.sticker(aspect: 3.0, radius: 64.0).cornerRadius, 14.0)
        XCTAssertEqual(self.sticker(scale: 1.5, radius: 64.0).cornerRadius, 64.0)
        XCTAssertEqual(self.sticker(radius: 0.0).extendingContentBottom(800.0), self.sticker(radius: 64.0).extendingContentBottom(800.0))
    }
}
