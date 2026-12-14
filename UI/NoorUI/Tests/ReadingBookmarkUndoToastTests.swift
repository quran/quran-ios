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

    func test_saved_showsFilledRibbonInSlotColorAndOffersUndo() {
        var didUndo = false
        let toast = ReadingBookmarkUndoToast.saved(bookmark(slot: .teal), name: nil, showsExplanation: false) { didUndo = true }

        toast.action?.handler()

        XCTAssertEqual(toast.icon?.systemImage, .bookmark)
        XCTAssertEqual(toast.icon?.color, ReadingBookmarkSlot.teal.swiftUIColor)
        XCTAssertTrue(didUndo)
    }

    func test_moved_withoutAName_namesOnlyTheDestination() {
        let toast = ReadingBookmarkUndoToast.moved(to: bookmark(slot: .orange), name: nil, showsExplanation: false) {}

        XCTAssertEqual(toast.message.accessibilityText, lFormat("ayah.menu.reading-bookmark.moved-to", ayah.localizedName))
    }

    func test_moved_namesTheBookmarkAsTheActionDid() {
        let toast = ReadingBookmarkUndoToast.moved(to: bookmark(slot: .orange), name: "Khatmah", showsExplanation: false) {}

        XCTAssertEqual(
            toast.message.accessibilityText,
            lFormat("bookmarks.reading.named.moved-to", "Khatmah", ayah.localizedName)
        )
    }

    // MARK: Private

    private let ayah = Quran.hafsMadani1405.suras[1].verses[254]

    private func bookmark(slot: ReadingBookmarkSlot) -> PlacedReadingBookmark {
        PlacedReadingBookmark(id: "bookmark", slot: slot, placement: .ayah(ayah), modifiedOn: .distantPast)
    }
}
#endif
