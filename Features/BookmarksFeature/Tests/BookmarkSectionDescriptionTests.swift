import XCTest
@testable import BookmarksFeature

final class BookmarkSectionDescriptionTests: XCTestCase {
    func test_text_staysWithOneItemAndGoesAtTwo() {
        XCTAssertEqual(BookmarkSectionDescription.text("Line", itemCount: 1), "Line")
        XCTAssertNil(BookmarkSectionDescription.text("Line", itemCount: 2))
        XCTAssertNil(BookmarkSectionDescription.text("Line", itemCount: nil))
    }
}
