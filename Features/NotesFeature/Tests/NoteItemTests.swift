//
//  NoteItemTests.swift
//
//
//  Created by Mohamed Afifi on 2026-07-10.
//

import Foundation
import Localization
import QuranAnnotations
import QuranKit
import XCTest
@testable import NotesFeature

final class NoteItemTests: XCTestCase {
    func test_id_usesNoteID() {
        let first = item(note: note(id: "first", body: "First"))
        let second = item(note: note(id: "second", body: "Second"))

        XCTAssertEqual(first.id, "first")
        XCTAssertEqual(second.id, "second")
        XCTAssertNotEqual(first.id, second.id)
    }

    func test_noteText_returnsNoteBody() {
        XCTAssertEqual(item(note: note(id: "note", body: "Note body")).noteText, "Note body")
    }

    func test_additionalVersesText_isNilForOneAyah() {
        XCTAssertNil(item(note: note(ayahs: 1 ... 1)).additionalVersesText)
    }

    /// The count reaches the plural string as a number, so each language picks its form.
    func test_additionalVersesText_countsTheAyahsAfterTheFirst() {
        XCTAssertEqual(item(note: note(ayahs: 1 ... 2)).additionalVersesText, lFormat("notes.verses-count", 1))
        XCTAssertEqual(item(note: note(ayahs: 1 ... 4)).additionalVersesText, lFormat("notes.verses-count", 3))
    }

    private func item(note: Note) -> NoteItem {
        NoteItem(note: note, quranText: "Verse text")
    }

    private func note(id: String = "note", body: String = "Note body", ayahs: ClosedRange<Int> = 1 ... 1) -> Note {
        Note(
            id: id,
            text: body,
            verses: verses(ayahs),
            modifiedDate: Date()
        )
    }

    /// Al-Fatihah ayahs in `range`.
    private func verses(_ range: ClosedRange<Int>) -> Set<AyahNumber> {
        Set(range.map { AyahNumber(quran: .hafsMadani1405, sura: 1, ayah: $0)! })
    }
}
