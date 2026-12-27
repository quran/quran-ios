//
//  AyahNotesViewModel.swift
//

import AnnotationsService
import Foundation
import NoorUI
import QuranAnnotations
import QuranKit
import SwiftUI
import UIx
import VLogging

@MainActor
final class AyahNotesViewModel: ObservableObject {
    // MARK: Lifecycle

    init(
        verses: [AyahNumber],
        noteService: MobileSyncNoteService
    ) {
        self.verses = Array(Set(verses)).sorted()
        self.noteService = noteService
    }

    // MARK: Internal

    @Published private(set) var notes: [Note] = []
    /// Whether `notes` came from the database yet, so an empty list means there are none.
    @Published private(set) var hasLoadedNotes = false
    @Published var editMode: EditMode = .inactive
    @Published var error: Error?
    /// The note to ask about before deleting it, since Undo can't bring it back.
    @Published var notePendingDeletion: Note?

    let verses: [AyahNumber]

    func start() async {
        await observeNotes()
    }

    /// Whether the database has notes on these ayahs, since `notes` can be late. True if it can't be read.
    func hasStoredNotes() async -> Bool {
        guard let quran = verses.first?.quran else {
            return false
        }
        do {
            let notes = try await noteService.notesSequence(quran: quran).first { _ in true }
            return notes?.contains { $0.intersects(verses: verses) } ?? true
        } catch {
            logger.error("Ayah notes: failed to read the stored notes: \(error)")
            return true
        }
    }

    /// - Returns: `nil` when the note isn't deleted now, such as one to ask about first.
    func deleteNote(_ note: Note) -> NoteDeletion? {
        guard noteService.canRestoreNote(note) else {
            logger.info("Ayah notes: confirm deleting a note that can't be restored")
            notePendingDeletion = note
            return nil
        }
        guard let remove = removeNote(note) else {
            return nil
        }
        return {
            guard await remove() else {
                return nil
            }
            // The toast can outlive this screen, so Undo keeps the view model alive until it restores.
            return NoteUndoToast.deleted(note) {
                Task { @MainActor in
                    await self.restoreDeletedNote(note)
                }
            }
        }
    }

    /// Deletes a note the user confirmed, with no Undo.
    func deleteConfirmedNote(_ note: Note) async {
        _ = await removeNote(note)?()
    }

    // MARK: Private

    private let noteService: MobileSyncNoteService
    private var pendingDeletionIDs: Set<Note.ID> = []

    /// Hides the note, then returns the operation that deletes it and says whether it did.
    private func removeNote(_ note: Note) -> (@MainActor @Sendable () async -> Bool)? {
        guard pendingDeletionIDs.insert(note.id).inserted else {
            return nil
        }
        guard let index = notes.firstIndex(where: { $0.id == note.id }) else {
            pendingDeletionIDs.remove(note.id)
            return nil
        }

        notes.remove(at: index)

        return { [weak self] in
            guard let self else { return false }
            defer { pendingDeletionIDs.remove(note.id) }
            do {
                try await noteService.removeNote(note)
                return true
            } catch is CancellationError {
                restore(note, at: index)
            } catch {
                logger.error("Ayah notes: failed to delete note: \(error)")
                restore(note, at: index)
                self.error = error
            }
            return false
        }
    }

    private func restoreDeletedNote(_ note: Note) async {
        logger.info("Ayah notes: undo deleting a note")
        do {
            try await noteService.restoreNote(note)
        } catch {
            logger.error("Ayah notes: failed to restore a deleted note: \(error)")
            self.error = error
        }
    }

    private func observeNotes() async {
        guard let quran = verses.first?.quran else {
            notes = []
            hasLoadedNotes = true
            return
        }

        do {
            for try await notes in noteService.notesSequence(quran: quran) {
                let matchingNotes = notes.filter {
                    $0.intersects(verses: verses) && !pendingDeletionIDs.contains($0.id)
                }
                self.notes = matchingNotes
                hasLoadedNotes = true
                if matchingNotes.isEmpty {
                    editMode = .inactive
                }
            }
        } catch is CancellationError {
        } catch {
            logger.error("Ayah notes: failed to observe notes: \(error)")
            self.error = error
        }
    }

    private func restore(_ note: Note, at index: Int) {
        notes.removeAll { $0.id == note.id }
        notes.insert(note, at: min(index, notes.endIndex))
    }
}
