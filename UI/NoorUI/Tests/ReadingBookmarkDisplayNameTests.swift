import QuranAnnotations
import QuranKit
import XCTest
@testable import NoorUI

final class ReadingBookmarkDisplayNameTests: XCTestCase {
    func test_defaultNames_followTheSyncedSlotNumbers() {
        XCTAssertEqual(ReadingBookmarkSlot.teal.displayName, "Reading Bookmark 1")
        XCTAssertEqual(ReadingBookmarkSlot.orange.displayName, "Reading Bookmark 2")
        XCTAssertEqual(ReadingBookmarkSlot.red.displayName, "Reading Bookmark 3")
    }

    func test_displayName_usesCustomNameAndFallsBackToSlot() {
        let ayah = Quran.hafsMadani1405.suras[1].verses[4]
        for (name, expected) in [("Hifz", "Hifz"), (nil, "Reading Bookmark 1"), ("  ", "Reading Bookmark 1")] {
            let bookmark = PlacedReadingBookmark(
                id: "teal", slot: .teal, placement: .ayah(ayah), modifiedOn: .distantPast, name: name
            )

            XCTAssertEqual(bookmark.displayName, expected)
            XCTAssertEqual(ReadingBookmark(bookmark).displayName, bookmark.displayName)
        }
    }
}
