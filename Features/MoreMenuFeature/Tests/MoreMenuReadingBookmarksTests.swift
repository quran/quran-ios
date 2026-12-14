#if QURAN_SYNC
import QuranAnnotations
import XCTest
@testable import MoreMenuFeature

@MainActor
final class MoreMenuReadingBookmarksTests: XCTestCase {
    func test_readerMenu_showsTheReadingBookmarksRowWithThePlacedRibbons() {
        let sut = makeViewModel(readingBookmarks: MoreMenuReadingBookmarksItem(placedSlots: [.teal, .red], open: {}))

        XCTAssertEqual(sut.readingBookmarks?.placedSlots, [.teal, .red])
    }

    func test_menuWithoutReadingBookmarks_hidesTheRow() {
        let sut = MoreMenuViewModel(model: MoreMenuModel(isWordPointerActive: false, state: MoreMenuControlsState(), isRegularHeight: false))

        XCTAssertNil(sut.readingBookmarks)
    }

    func test_tappingTheRow_opensTheReadingBookmarksList() {
        var openCount = 0
        let sut = makeViewModel(readingBookmarks: MoreMenuReadingBookmarksItem(placedSlots: [], open: { openCount += 1 }))

        sut.showReadingBookmarks()

        XCTAssertEqual(openCount, 1)
    }

    private func makeViewModel(readingBookmarks: MoreMenuReadingBookmarksItem) -> MoreMenuViewModel {
        MoreMenuViewModel(model: MoreMenuModel(
            isWordPointerActive: false,
            state: MoreMenuControlsState(),
            isRegularHeight: false,
            readingBookmarks: readingBookmarks
        ))
    }
}
#endif
