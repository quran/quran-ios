import AnnotationsService
import AppDependenciesFake
import QuranKit
import XCTest
@testable import ReadingBookmarkMenuFeature

@MainActor
final class AddReadingBookmarkSheetTests: XCTestCase {
    /// By default a sheet covers the whole screen on an iPhone in landscape.
    func test_sheet_staysAttachedToTheBottomInLandscape_atItsOwnWidth() throws {
        let sut = AddReadingBookmarkBuilder(container: AppDependenciesFake()).build(
            bookmarks: ReadingBookmarks([], quran: .hafsMadani1405),
            place: nil,
            added: { _, _ in },
            limitReached: {}
        )

        let sheet = try XCTUnwrap(sut.sheetPresentationController)
        XCTAssertTrue(sheet.prefersEdgeAttachedInCompactHeight)
        XCTAssertTrue(sheet.widthFollowsPreferredContentSizeWhenEdgeAttached)
        XCTAssertEqual(sut.preferredContentSize.width, 400)
    }
}
