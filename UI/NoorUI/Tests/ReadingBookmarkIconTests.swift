import XCTest
@testable import NoorUI

final class ReadingBookmarkIconTests: XCTestCase {
    func test_stack_isTemplateRenderedAtNavigationBarSize() {
        let stack = ReadingBookmarkIcon.stack

        XCTAssertEqual(stack.size, CGSize(width: 24, height: 24))
        XCTAssertEqual(stack.renderingMode, .alwaysTemplate)
    }
}
