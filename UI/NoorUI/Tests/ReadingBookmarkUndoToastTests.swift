#if QURAN_SYNC
import Localization
import QuranAnnotations
import QuranKit
import QuranLocalization
import XCTest
@testable import NoorUI

final class ReadingBookmarkUndoToastTests: XCTestCase {
    func test_removed_showsOutlineRibbonInSlotColor() {
        let toast = ReadingBookmarkUndoToast.removed(bookmark(slot: .red), name: nil) {}

        XCTAssertEqual(toast.icon?.systemImage, .bookmarkOutline)
        XCTAssertEqual(toast.icon?.color, ReadingBookmarkSlot.red.swiftUIColor)
    }

    func test_saved_showsFilledRibbonInSlotColor() {
        let toast = ReadingBookmarkUndoToast.saved(bookmark(slot: .teal), name: nil, showsExplanation: false) {}

        XCTAssertEqual(toast.icon?.systemImage, .bookmark)
        XCTAssertEqual(toast.icon?.color, ReadingBookmarkSlot.teal.swiftUIColor)
    }

    func test_moved_namesTheBookmarkOnlyWhenGivenAName() {
        let unnamed = ReadingBookmarkUndoToast.moved(to: bookmark(slot: .orange), name: nil, showsExplanation: false) {}
        let named = ReadingBookmarkUndoToast.moved(to: bookmark(slot: .orange), name: "Khatmah", showsExplanation: false) {}

        XCTAssertEqual(unnamed.message.accessibilityText, lFormat("ayah.menu.reading-bookmark.moved-to", ayah.localizedName))
        XCTAssertEqual(named.message.accessibilityText, lFormat("bookmarks.reading.named.moved-to", "Khatmah", ayah.localizedName))
    }

    func test_savedMovedAndRemoved_replaceEachOther() {
        let saved = ReadingBookmarkUndoToast.saved(bookmark(slot: .red), name: nil, showsExplanation: true) {}
        let moved = ReadingBookmarkUndoToast.moved(to: bookmark(slot: .red), name: nil, showsExplanation: false) {}
        let removed = ReadingBookmarkUndoToast.removed(bookmark(slot: .red), name: nil) {}

        XCTAssertTrue(moved.replaces(saved))
        XCTAssertTrue(removed.replaces(moved))
        XCTAssertTrue(saved.replaces(removed))
    }

    func test_otherToastsAndReadingBookmarkToasts_doNotReplaceEachOther() {
        let saved = ReadingBookmarkUndoToast.saved(bookmark(slot: .red), name: nil, showsExplanation: false) {}

        XCTAssertFalse(Toast("Collection created").replaces(saved))
        XCTAssertFalse(saved.replaces(Toast("Collection created")))
    }

    // MARK: Private

    private let ayah = Quran.hafsMadani1405.suras[1].verses[254]

    private func bookmark(slot: ReadingBookmarkSlot) -> PlacedReadingBookmark {
        PlacedReadingBookmark(id: "bookmark", slot: slot, placement: .ayah(ayah), modifiedOn: .distantPast)
    }
}
#endif
