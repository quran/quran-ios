#if QURAN_SYNC
import XCTest
@testable import MoreMenuFeature

@MainActor
final class MoreMenuReadingBookmarksTests: XCTestCase {
    // MARK: Internal

    func test_tappingTheRow_tellsTheListener() {
        let sut = makeViewModel()
        let listener = MoreMenuListenerSpy()
        sut.listener = listener

        sut.showReadingBookmarks()

        XCTAssertEqual(listener.readingBookmarksTapCount, 1)
    }

    // MARK: Private

    private func makeViewModel() -> MoreMenuViewModel {
        MoreMenuViewModel(model: MoreMenuModel(
            isWordPointerActive: false,
            state: MoreMenuControlsState(),
            isRegularHeight: false,
            readingBookmarkPlacedSlots: []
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
