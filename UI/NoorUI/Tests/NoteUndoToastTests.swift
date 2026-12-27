import QuranAnnotations
import QuranKit
import XCTest
@testable import NoorUI

final class NoteUndoToastTests: XCTestCase {
    func test_deleted_showsTheNoteOnOneLine() {
        let toast = NoteUndoToast.deleted(note("First line\n\nSecond line")) {}

        XCTAssertEqual(toast.message.accessibilityText, "Note deleted")
        XCTAssertEqual(toast.subtitle?.accessibilityText, "First line Second line")
    }

    func test_deleted_cutsALongNote() {
        let fits = String(repeating: "a", count: 80)

        XCTAssertEqual(NoteUndoToast.deleted(note(fits)) {}.subtitle?.accessibilityText, fits)
        XCTAssertEqual(NoteUndoToast.deleted(note(fits + "b")) {}.subtitle?.accessibilityText, fits + "…")
    }

    func test_deleted_replacesOnlyAnEarlierDelete() {
        let first = NoteUndoToast.deleted(note("First note")) {}
        let second = NoteUndoToast.deleted(note("Second note")) {}

        XCTAssertTrue(second.replaces(first))
        XCTAssertFalse(second.replaces(Toast("Saved")))
    }

    func test_deleted_undoesOnce() {
        var undoCount = 0
        let toast = NoteUndoToast.deleted(note("A note")) { undoCount += 1 }

        toast.action?.handler()
        toast.action?.handler()

        XCTAssertEqual(undoCount, 1)
    }

    // MARK: Private

    private func note(_ text: String) -> Note {
        Note(id: "note", text: text, verses: [Quran.hafsMadani1405.suras[0].verses[0]], modifiedDate: .distantPast)
    }
}
