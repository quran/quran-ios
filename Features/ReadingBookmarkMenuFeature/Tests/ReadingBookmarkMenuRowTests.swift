import Localization
import NoorUI
import QuranAnnotations
import QuranKit
import SwiftUI
import XCTest
@testable import ReadingBookmarkMenuFeature

@MainActor
final class ReadingBookmarkMenuRowTests: XCTestCase {
    func test_unplacedBookmark_offersSetHere() {
        let row = makeRow(place: nil, target: .ayah(ayah(2)))

        XCTAssertEqual(row.action, .setHere)
        XCTAssertEqual(row.actionStyle, .plain)
        XCTAssertEqual(row.subtitle.accessibilityText, l("bookmarks.reading.not-placed"))
    }

    func test_bookmarkAtCurrentAyah_offersAClearNamingIt() {
        let row = makeRow(slot: .orange, place: .ayah(ayah(2)), target: .ayah(ayah(2)))

        XCTAssertEqual(row.action, .clear)
        XCTAssertEqual(row.actionStyle, .plain)
        XCTAssertEqual(row.actionAccessibilityLabel, lFormat("bookmarks.reading.clear-named", l("highlight.color.orange")))
        XCTAssertEqual(row.subtitle.accessibilityText, l("bookmarks.reading.saved-here"))
    }

    func test_bookmarkAtAnotherAyah_offersMoveHere() {
        let row = makeRow(place: .ayah(ayah(3)), target: .ayah(ayah(2)))

        XCTAssertEqual(row.action, .moveHere)
        XCTAssertEqual(row.actionStyle, .prominent)
        XCTAssertEqual(
            row.subtitle.accessibilityText,
            lFormat("bookmarks.reading.location", "Al-Fātihah, Ayah 3")
        )
    }

    func test_bookmarkAtCurrentPage_offersClear() {
        let page = Quran.hafsMadani1405.pages[40]
        let row = makeRow(place: .page(page), target: .page(page))

        XCTAssertEqual(row.action, .clear)
        XCTAssertEqual(row.subtitle.accessibilityText, l("bookmarks.reading.saved-here"))
    }

    func test_bookmarkOnOtherPageOfSpread_offersClear() {
        let firstPage = Quran.hafsMadani1405.pages[298]
        let secondPage = Quran.hafsMadani1405.pages[299]
        let row = makeRow(place: .page(secondPage), target: .page(firstPage), otherPlaces: [.page(secondPage)])

        XCTAssertEqual(row.action, .clear)
        XCTAssertEqual(row.subtitle.accessibilityText, l("bookmarks.reading.saved-here"))
    }

    func test_pageBookmarkAtAyahTarget_offersMoveHere() {
        let page = Quran.hafsMadani1405.pages[199]
        let row = makeRow(place: .page(page), target: .ayah(ayah(2)))

        XCTAssertEqual(row.action, .moveHere)
        XCTAssertEqual(
            row.subtitle.accessibilityText,
            lFormat("bookmarks.reading.location", "At-Tawbah, Page 200")
        )
    }

    func test_edit_offersDeleteOnlyForABookmarkInUse() {
        let here = ReadingBookmarkPlace.ayah(ayah(2))

        XCTAssertTrue(makeRow(place: here, target: here).item.canDelete)
        XCTAssertTrue(makeRow(name: "Khatmah", place: nil, target: here).item.canDelete)
        XCTAssertFalse(makeRow(place: nil, target: here).item.canDelete)
    }

    private func makeRow(
        slot: ReadingBookmarkSlot = .teal,
        name: String? = nil,
        place: ReadingBookmarkPlace?,
        target: ReadingBookmarkPlace,
        otherPlaces: [ReadingBookmarkPlace] = []
    ) -> ReadingBookmarkMenuRow {
        ReadingBookmarkMenuRow(
            item: .init(slot: slot, name: name, place: place),
            currentPlaces: [target] + otherPlaces,
            name: .constant(""),
            isEnabled: true,
            editMode: .inactive,
            save: { true },
            delete: {},
            select: {}
        )
    }

    private func ayah(_ number: Int) -> AyahNumber {
        AyahNumber(quran: .hafsMadani1405, sura: 1, ayah: number)!
    }
}
