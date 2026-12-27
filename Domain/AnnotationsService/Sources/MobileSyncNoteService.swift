//
//  MobileSyncNoteService.swift
//
//  Created by Ahmed Nabil on 2026-05-16.
//

import Foundation
import MobileCore
import QuranAnnotations
import QuranKit
import Utilities

public struct MobileSyncNoteService {
    // MARK: Lifecycle

    public init(quranDataService: MobileSyncDataService) {
        self.quranDataService = quranDataService
    }

    // MARK: Public

    public func notesSequence(quran: Quran) -> AnyAsyncSequence<[QuranAnnotations.Note]> {
        let sequence = quranDataService.notesSequence()
            .map { notes in
                Self.notes(from: notes, quran: quran)
            }
        return .init(sequence)
    }

    public func createNote(body: String, startAyah: AyahNumber, endAyah: AyahNumber) async throws {
        try await mapTextLengthLimit {
            try await quranDataService.createNote(
                body: body,
                startSura: startAyah.sura.suraNumber,
                startAyah: startAyah.ayah,
                endSura: endAyah.sura.suraNumber,
                endAyah: endAyah.ayah
            )
        }
    }

    /// Changes only the note's text. A note's verse range never changes.
    public func updateNote(_ note: QuranAnnotations.Note, body: String) async throws {
        try await mapTextLengthLimit {
            try await quranDataService.updateNote(id: note.id, body: body)
        }
    }

    /// Whether `restoreNote(_:)` can recreate the note, once it's deleted, with the same text, verses, and modified
    /// date.
    ///
    /// A note from Quran.com can cover several separate ranges, and an old imported one can be shorter or longer
    /// than the server allows. A new note can be neither, so ask before deleting them.
    public func canRestoreNote(_ note: QuranAnnotations.Note) -> Bool {
        let length = note.text.trimmingCharacters(in: .whitespacesAndNewlines).utf16.count
        return Self.bodyLengthLimits.contains(length) && note.verses.consecutiveRanges().count == 1
    }

    /// Recreates a deleted note with its text, verses, and modified date, for a note that `canRestoreNote(_:)` allows.
    ///
    /// It's a new note with a new ID, and its creation date becomes the modified date.
    public func restoreNote(_ note: QuranAnnotations.Note) async throws {
        try await mapTextLengthLimit {
            try await quranDataService.createNote(
                body: note.text,
                startSura: note.startAyah.sura.suraNumber,
                startAyah: note.startAyah.ayah,
                endSura: note.endAyah.sura.suraNumber,
                endAyah: note.endAyah.ayah,
                timestamp: note.modifiedDate
            )
        }
    }

    public func removeNote(_ note: QuranAnnotations.Note) async throws {
        try await quranDataService.deleteNote(id: note.id)
    }

    // MARK: Internal

    static func notes(from notes: [MobileSyncNote], quran: Quran) -> [QuranAnnotations.Note] {
        notes.compactMap { note(from: $0, quran: quran) }
            .sorted { $0.modifiedDate > $1.modifiedDate }
    }

    /// Maps every range of the note; a note with a range this Quran doesn't have is skipped.
    static func note(from note: MobileSyncNote, quran: Quran) -> QuranAnnotations.Note? {
        var verses = Set<AyahNumber>()
        for range in note.ranges {
            guard let start = AyahNumber(quran: quran, sura: range.startSura, ayah: range.startAyah),
                  let end = AyahNumber(quran: quran, sura: range.endSura, ayah: range.endAyah),
                  start <= end
            else {
                return nil
            }
            verses.formUnion(start.array(to: end))
        }
        guard !verses.isEmpty else {
            return nil
        }

        return QuranAnnotations.Note(
            id: note.id,
            text: note.body,
            verses: verses,
            modifiedDate: note.lastUpdated
        )
    }

    // MARK: Private

    /// The server's limits, in UTF-16 units of the trimmed text. `createNote` throws outside them.
    private static let bodyLengthLimits = 6 ... 10000

    private let quranDataService: MobileSyncDataService
}
