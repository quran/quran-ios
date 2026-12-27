import Localization
import QuranAnnotations
import QuranKit
import QuranLocalization
import XCTest
@testable import NoorUI

final class ReadingBookmarkUndoToastTests: XCTestCase {
    func test_cleared_showsOutlineRibbonInSlotColor() {
        let toast = ReadingBookmarkUndoToast.cleared(bookmark(slot: .red), name: nil) {}

        XCTAssertEqual(toast.icon?.systemImage, .bookmarkOutline)
        XCTAssertEqual(toast.icon?.color, ReadingBookmarkSlot.red.swiftUIColor)
    }

    func test_saved_showsFilledRibbonInSlotColor() {
        let toast = ReadingBookmarkUndoToast.saved(bookmark(slot: .teal), name: nil, showsExplanation: false) {}

        XCTAssertEqual(toast.icon?.systemImage, .bookmark)
        XCTAssertEqual(toast.icon?.color, ReadingBookmarkSlot.teal.swiftUIColor)
    }

    func test_moved_namesTheBookmarkOnlyWhenGivenAName() {
        let unnamed = moved(from: .ayah(ayah), name: nil)
        let named = moved(from: .ayah(ayah), name: "Khatmah")

        XCTAssertEqual(unnamed.message.accessibilityText, lFormat("ayah.menu.reading-bookmark.moved-to", ayah.localizedName))
        XCTAssertEqual(named.message.accessibilityText, lFormat("bookmarks.reading.named.moved-to", "Khatmah", ayah.localizedName))
    }

    func test_moved_saysWhereItCameFrom() {
        XCTAssertEqual(moved(from: .page(page)).subtitle?.accessibilityText, "From Page 3")
        XCTAssertEqual(
            moved(from: .ayah(ayah)).subtitle?.accessibilityText,
            lFormat("bookmarks.reading.toast.moved-from", ayah.localizedName)
        )
    }

    func test_cleared_saysWhatWasClearedAndWhereItWas() {
        let unnamed = ReadingBookmarkUndoToast.cleared(bookmark(slot: .red, place: .page(page)), name: nil) {}
        let named = ReadingBookmarkUndoToast.cleared(bookmark(slot: .red, place: .page(page)), name: "Khatmah") {}

        XCTAssertEqual(unnamed.message.accessibilityText, "Reading bookmark cleared")
        XCTAssertEqual(named.message.accessibilityText, "Khatmah cleared")
        XCTAssertEqual(named.subtitle?.accessibilityText, "Was at Al-Baqarah, Page 3")
    }

    func test_deleted_saysWhereItWasOnlyIfItHadAPlace() {
        let unnamed = ReadingBookmarkUndoToast.deleted(
            ReadingBookmark(id: "", slot: .teal, place: .page(page), modifiedOn: .distantPast, name: nil)
        ) {}
        let unplaced = ReadingBookmarkUndoToast.deleted(
            ReadingBookmark(id: "", slot: .red, place: nil, modifiedOn: .distantPast, name: "Khatmah")
        ) {}

        XCTAssertEqual(unnamed.message.accessibilityText, "Teal deleted")
        XCTAssertEqual(unnamed.subtitle?.accessibilityText, "Was at Al-Baqarah, Page 3")
        XCTAssertEqual(unplaced.message.accessibilityText, "Khatmah deleted")
        XCTAssertNil(unplaced.subtitle)
    }

    func test_savedMovedAndCleared_replaceEachOther() {
        let saved = ReadingBookmarkUndoToast.saved(bookmark(slot: .red), name: nil, showsExplanation: true) {}
        let moved = moved(from: .page(page))
        let cleared = ReadingBookmarkUndoToast.cleared(bookmark(slot: .red), name: nil) {}

        XCTAssertTrue(moved.replaces(saved))
        XCTAssertTrue(cleared.replaces(moved))
        XCTAssertTrue(saved.replaces(cleared))
    }

    // MARK: Private

    private let ayah = Quran.hafsMadani1405.suras[1].verses[254]
    private let page = Quran.hafsMadani1405.pages[2]

    private func moved(from place: ReadingBookmarkPlace, name: String? = nil) -> Toast {
        ReadingBookmarkUndoToast.moved(to: bookmark(slot: .orange), from: place, name: name, showsExplanation: false) {}
    }

    private func bookmark(slot: ReadingBookmarkSlot, place: ReadingBookmarkPlace? = nil) -> PlacedReadingBookmark {
        PlacedReadingBookmark(id: "bookmark", slot: slot, place: place ?? .ayah(ayah), modifiedOn: .distantPast)
    }
}
