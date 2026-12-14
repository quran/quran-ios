#if QURAN_SYNC
import QuranAnnotations
import XCTest
@testable import MoreMenuFeature

@MainActor
final class MoreMenuReadingBookmarksTests: XCTestCase {
    // MARK: Internal

    func test_readerMenu_showsTheRowWithThePlacedRibbons() {
        let sut = makeViewModel(readingBookmarkPlacedSlots: [.teal, .red])

        XCTAssertEqual(sut.readingBookmarkPlacedSlots, [.teal, .red])
    }

    func test_tappingTheRow_tellsTheListener() {
        let sut = makeViewModel(readingBookmarkPlacedSlots: [])
        let listener = MoreMenuListenerSpy()
        sut.listener = listener

        sut.showReadingBookmarks()

        XCTAssertEqual(listener.readingBookmarksTapCount, 1)
    }

    // MARK: Private

    private func makeViewModel(readingBookmarkPlacedSlots: Set<ReadingBookmarkSlot>?) -> MoreMenuViewModel {
        MoreMenuViewModel(model: MoreMenuModel(
            isWordPointerActive: false,
            state: MoreMenuControlsState(),
            isRegularHeight: false,
            readingBookmarkPlacedSlots: readingBookmarkPlacedSlots
        ))
    }
}

private final class MoreMenuListenerSpy: MoreMenuListener {
    private(set) var readingBookmarksTapCount = 0

    func onTranslationsSelectionsTapped() {}

    func onIsWordPointerActiveUpdated(to isWordPointerActive: Bool) {}

    func onReadingBookmarksTapped() {
        readingBookmarksTapCount += 1
    }
}
#endif
