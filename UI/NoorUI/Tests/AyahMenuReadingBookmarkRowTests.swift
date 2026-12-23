import QuranAnnotations
import QuranKit
import XCTest
@testable import NoorUI

/// The reading bookmark button's subtitle and VoiceOver value. The strings come from the test process's
/// localization, so these expectations assume it runs in English, like the other NoorUI tests.
final class AyahMenuReadingBookmarkRowTests: XCTestCase {
    func test_unnamedReadingElsewhere_saysWhereItIs() {
        let row = row(.teal, at: .elsewhere(.ayah(ayah(5))))

        XCTAssertEqual(row.subtitle.accessibilityText, "at Al-Baqarah, Ayah 5")
        XCTAssertEqual(row.subtitleLines.map(\.accessibilityText), [], "Nothing to break")
        XCTAssertEqual(row.accessibilityValue, "Reading Bookmark 1, at Al-Baqarah, Ayah 5")
    }

    func test_unnamedReadingOnAnotherPage_saysWhichPage() {
        let row = row(.teal, at: .elsewhere(.page(Quran.hafsMadani1405.pages[1])))

        XCTAssertEqual(row.subtitle.accessibilityText, "at Al-Baqarah, Page 2")
        XCTAssertEqual(row.accessibilityValue, "Reading Bookmark 1, at Al-Baqarah, Page 2")
    }

    /// Where the subtitle doesn't fit one line, the name and location each take a line, so the dot never starts or
    /// ends one.
    func test_namedReadingElsewhere_namesItBeforeWhereItIs() {
        let row = row(.orange, name: "Khatmah", at: .elsewhere(.ayah(ayah(5))))

        XCTAssertEqual(row.subtitle.accessibilityText, "Khatmah · at Al-Baqarah, Ayah 5")
        XCTAssertEqual(row.subtitleLines.map(\.accessibilityText), ["Khatmah", "at Al-Baqarah, Ayah 5"])
        XCTAssertEqual(row.accessibilityValue, "Reading Bookmark: Khatmah, at Al-Baqarah, Ayah 5")
        XCTAssertEqual(row.readerAccessibilityLabel, "Reading Bookmark")
        XCTAssertEqual(row.nameAndLocationAccessibilityText, "Khatmah, at Al-Baqarah, Ayah 5")
    }

    /// Like the other states, it has a subtitle, so the button keeps its height when the reading moves here.
    func test_readingHere_saysItsSavedHere() {
        let row = row(.red, at: .here)

        XCTAssertEqual(row.subtitle.accessibilityText, "Saved here")
        XCTAssertEqual(row.accessibilityValue, "Reading Bookmark 3, Saved here")
    }

    func test_unplacedReading_saysItsNotPlacedYet() {
        let row = row(.teal, at: .unplaced)

        XCTAssertEqual(row.subtitle.accessibilityText, "Not placed yet")
        XCTAssertEqual(row.accessibilityValue, "Reading Bookmark 1, Not placed yet")
    }

    /// The badge is beside the title, which is all the button's label reads, so the value reads it.
    func test_newBadge_isReadAfterTheValue() {
        let row = row(.teal, at: .unplaced, showsNewBadge: true)

        XCTAssertEqual(row.accessibilityValue, "Reading Bookmark 1, Not placed yet, New")
    }

    // MARK: Private

    private func row(
        _ slot: ReadingBookmarkSlot,
        name: String? = nil,
        at location: AyahMenuUI.ReadingBookmarkRow.Location,
        showsNewBadge: Bool = false
    ) -> AyahMenuUI.ReadingBookmarkRow {
        AyahMenuUI.ReadingBookmarkRow(slot: slot, title: "Move here", name: name, location: location, showsNewBadge: showsNewBadge)
    }

    private func ayah(_ number: Int) -> AyahNumber {
        AyahNumber(quran: .hafsMadani1405, sura: 2, ayah: number)!
    }
}
