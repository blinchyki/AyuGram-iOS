import XCTest
import UIKit
import Display
@testable import ChatListUI

final class ChatListFontMetricsTests: XCTestCase {
    private func layout(_ text: String?, size: CGFloat, lines: Int = 1) -> TextNodeLayout {
        let font = UIFont.systemFont(ofSize: size, weight: .medium)
        let arguments = TextNodeLayoutArguments(
            attributedString: text.map { NSAttributedString(string: $0, attributes: [.font: font]) },
            maximumNumberOfLines: lines,
            truncationType: .end,
            constrainedSize: CGSize(width: 320.0, height: .greatestFiniteMagnitude)
        )
        return TextNode.asyncLayout(nil)(arguments).0
    }

    func testSmallFontReservesSystemHeightAtEachListSize() {
        for baseSize: CGFloat in [13, 14, 15, 16, 17, 21, 24] {
            let small = (baseSize * 0.8).rounded()
            let title = self.layout("Чат", size: small)
            let measure = self.layout(" ", size: small)
            let reference = self.layout(" ", size: baseSize)
            let heights = chatListRowFontHeights(title: title, measure: measure, minimumTitleSize: baseSize, lineSpacing: 0.12)
            XCTAssertLessThan(measure.size.height, reference.size.height)
            XCTAssertEqual(heights.line, reference.size.height)
            XCTAssertEqual(heights.title, reference.size.height)
        }
    }

    func testTwoLineForumAndAbsentCommandTitles() {
        let measure = self.layout(" ", size: 13)
        let title = self.layout("Тема\nчата", size: 13, lines: 2)
        let reference = self.layout("Тема\nчата", size: 16, lines: 2)
        let forum = chatListRowFontHeights(title: title, measure: measure, minimumTitleSize: 16, lineSpacing: 0.12)
        XCTAssertEqual(title.numberOfLines, 2)
        XCTAssertEqual(forum.title, reference.size.height)
        let command = chatListRowFontHeights(title: self.layout(nil, size: 13), measure: measure, minimumTitleSize: 16, lineSpacing: 0.12)
        XCTAssertEqual(command.title, 0)
        XCTAssertEqual(command.line, self.layout(" ", size: 16).size.height)
    }

    func testLargerFontAndUnadjustedRowsKeepTheirOwnMeasurements() {
        let large = self.layout("Чат", size: 21)
        let largeHeights = chatListRowFontHeights(title: large, measure: large, minimumTitleSize: 16, lineSpacing: 0.12)
        XCTAssertEqual(largeHeights.title, large.size.height)
        XCTAssertEqual(largeHeights.line, large.size.height)
        let small = self.layout(" ", size: 13)
        let unchanged = chatListRowFontHeights(title: large, measure: small, minimumTitleSize: nil, lineSpacing: 0.12)
        XCTAssertEqual(unchanged.title, large.size.height)
        XCTAssertEqual(unchanged.line, small.size.height)
    }
}
