//
//  NoteEditorViewModel.swift
//  Quran
//
//  Created by Afifi, Mohamed on 12/20/20.
//  Copyright © 2020 Quran.com. All rights reserved.
//

import Analytics
import AnnotationsService
import Combine
import Crashing
#if QURAN_SYNC
import FeaturesSupport
#endif
import Foundation
import NoorUI
import QuranAnnotations
import QuranKit
import QuranText
import QuranTextKit
import ReadingService
import VLogging

@MainActor
public protocol NoteEditorListener: AnyObject {
    func dismissNoteEditor()
}

@MainActor
final class NoteEditorViewModel {
    // MARK: Lifecycle

    #if QURAN_SYNC
    init(
        noteService: MobileSyncNoteService,
        analytics: AnalyticsLibrary,
        mode: NoteEditorMode,
        textService: QuranTextDataService,
        signInNudge: SyncSignInNudge,
        showToast: @escaping (Toast) -> Void
    ) {
        self.noteService = noteService
        self.analytics = analytics
        self.mode = mode
        self.textService = textService
        self.signInNudge = signInNudge
        self.showToast = showToast
        reading = ReadingPreferences.shared.reading
        observeReadingChanges()
    }
    #else
    init(
        noteService: NoteEditorLegacyServicing,
        note: Note,
        textService: QuranTextDataService
    ) {
        self.note = note
        self.noteService = noteService
        self.textService = textService
        reading = ReadingPreferences.shared.reading
        observeReadingChanges()
    }
    #endif

    // MARK: Internal

    enum DeleteConfirmationStyle: Equatable {
        case note
        case syncedNote
    }

    static let minimumNoteBodyLength = 6

    weak var listener: NoteEditorListener?
    @Published private(set) var reading: Reading
    @Published private(set) var textLengthLimitError: TextLengthLimitError?
    /// Whether Done is saving, so Cancel waits for it.
    @Published private(set) var isSaving = false

    var minimumNoteBodyLength: Int { Self.minimumNoteBodyLength }

    var showsColors: Bool {
        #if QURAN_SYNC
        return false
        #else
        return true
        #endif
    }

    var deleteConfirmationStyle: DeleteConfirmationStyle {
        #if QURAN_SYNC
        return .syncedNote
        #else
        return .note
        #endif
    }

    var hasNoteText: Bool {
        !trimmedNoteText.isEmpty
    }

    var canSubmitNote: Bool {
        trimmedNoteText.count >= minimumNoteBodyLength
    }

    /// An unchanged note closes as it is, even one too short to save, such as a note that doesn't sync until fixed.
    var canDismissNote: Bool {
        !hasChanges || !hasNoteText || canSubmitNote
    }

    /// Text differs from the stored note, or a new note has text that isn't just whitespace.
    /// Legacy notes count a new color too.
    var hasChanges: Bool {
        #if QURAN_SYNC
        return hasTextChanges
        #else
        return hasTextChanges || (editableNote?.selectedColor ?? note.color) != note.color
        #endif
    }

    /// Unsaved changes block swipe-to-dismiss so the swipe asks to discard them, like Cancel.
    var allowsInteractiveDismissal: Bool {
        !hasChanges
    }

    /// A new synced note is backed out of with Cancel. Legacy notes keep Delete, which also removes the
    /// highlight that opening the editor added.
    var canDeleteNote: Bool {
        #if QURAN_SYNC
        if case .edit = mode {
            return true
        }
        return false
        #else
        return true
        #endif
    }

    func fetchNote() async throws -> EditableNote {
        do {
            let versesText = try await getTextForVerses(verses)
            let ayahRanges = verses.consecutiveRanges()
            guard !ayahRanges.isEmpty else {
                throw NoteEditorError.noVerses
            }
            logger.info("NoteEditor: note loaded")
            let editableNote = EditableNote(
                ayahRanges: ayahRanges,
                ayahText: versesText,
                reading: reading,
                editedSince: editedSince,
                selectedColor: selectedColor,
                note: body
            )
            self.editableNote = editableNote
            return editableNote
        } catch {
            crasher.recordError(error, reason: "Failed to retrieve note text")
            throw error
        }
    }

    @discardableResult
    func commitEditsAndExit(dismissOnSave: Bool) async -> Bool {
        logger.info("NoteEditor: done tapped")
        #if QURAN_SYNC
        guard hasNoteText else {
            if dismissOnSave {
                listener?.dismissNoteEditor()
            }
            return dismissOnSave
        }
        #else
        guard hasNoteText || dismissOnSave else {
            return false
        }
        #endif

        guard hasChanges else {
            if dismissOnSave {
                listener?.dismissNoteEditor()
            }
            return dismissOnSave
        }

        guard !hasNoteText || canSubmitNote else {
            return false
        }

        isSaving = true
        defer { isSaving = false }
        do {
            #if QURAN_SYNC
            analytics.logEvent("UpdateNoteVersesNum", value: Set(verses).count.description)
            switch mode {
            case .create(let verses):
                guard let start = verses.min(), let end = verses.max() else {
                    return false
                }
                try await noteService.createNote(body: noteText, startAyah: start, endAyah: end)
            case .edit(let note):
                try await noteService.updateNote(note, body: noteText)
            }
            #else
            try await noteService.setNote(
                noteText,
                verses: note.verses,
                color: editableNote?.selectedColor ?? note.color
            )
            #endif
            logger.info("NoteEditor: note saved")
            #if QURAN_SYNC
            if case .create = mode, let toast = await signInNudge.toast(after: .note) {
                showToast(toast)
            }
            #endif
            if dismissOnSave {
                listener?.dismissNoteEditor()
            }
            return true
        } catch let error as TextLengthLimitError {
            logger.info("NoteEditor: note length rejected. Bound: \(error.bound), limit: \(error.limit)")
            textLengthLimitError = error
            return false
        } catch {
            crasher.recordError(error, reason: "Failed to set note")
            return false
        }
    }

    /// Closes without saving when nothing changed. Returns false when the changes need a discard confirmation.
    @discardableResult
    func cancel() -> Bool {
        logger.info("NoteEditor: cancel tapped")
        guard !hasChanges else {
            return false
        }
        listener?.dismissNoteEditor()
        return true
    }

    /// Closes without saving the edits, leaving the stored note as it was.
    func discardChangesAndExit() {
        logger.info("NoteEditor: discard changes")
        listener?.dismissNoteEditor()
    }

    func forceDelete() async {
        logger.info("NoteEditor: force delete note")
        #if QURAN_SYNC
        // Delete shows only for a saved note.
        guard case .edit(let note) = mode else {
            return
        }
        #endif

        do {
            #if QURAN_SYNC
            try await noteService.removeNote(note)
            #else
            try await noteService.removeNotes(with: Array(note.verses))
            #endif
            logger.info("NoteEditor: notes removed")
            listener?.dismissNoteEditor()
        } catch {
            crasher.recordError(error, reason: "Failed to delete note")
        }
    }

    // MARK: Private

    #if QURAN_SYNC
    private let noteService: MobileSyncNoteService
    private let analytics: AnalyticsLibrary
    private let mode: NoteEditorMode
    private let signInNudge: SyncSignInNudge
    /// Shows the sign-in reminder after a new note saves, before the editor closes.
    private let showToast: (Toast) -> Void
    #else
    private let noteService: NoteEditorLegacyServicing
    private let note: Note
    #endif
    private let textService: QuranTextDataService
    private let readingPreferences = ReadingPreferences.shared

    private var editableNote: EditableNote?
    private var cancellables: Set<AnyCancellable> = []

    private func observeReadingChanges() {
        readingPreferences.$reading
            .sink { [weak self] reading in
                self?.reading = reading
                self?.editableNote?.updateReading(reading)
            }
            .store(in: &cancellables)
    }

    private var noteText: String {
        editableNote?.note ?? body
    }

    private var trimmedNoteText: String {
        noteText.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Saving stores the text as typed, so an edited note compares it as is. A note with no text yet
    /// counts only text that isn't whitespace, which saving wouldn't keep as a note either.
    private var hasTextChanges: Bool {
        guard !body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return hasNoteText
        }
        return noteText != body
    }

    private var selectedColor: HighlightColor {
        #if QURAN_SYNC
        return .pink
        #else
        return note.color
        #endif
    }

    private var verses: [AyahNumber] {
        #if QURAN_SYNC
        switch mode {
        case .create(let verses):
            return verses
        case .edit(let note):
            return note.verses
        }
        #else
        return Array(note.verses)
        #endif
    }

    private var body: String {
        #if QURAN_SYNC
        switch mode {
        case .create:
            return ""
        case .edit(let note):
            return note.text
        }
        #else
        return note.text ?? ""
        #endif
    }

    private var editedSince: String {
        #if QURAN_SYNC
        switch mode {
        case .create:
            return ""
        case .edit(let note):
            return note.modifiedDate.timeAgo()
        }
        #else
        return note.modifiedDate.timeAgo()
        #endif
    }

    private func getTextForVerses(_ verses: [AyahNumber]) async throws -> QuranText {
        try await textService.numberedArabicText(for: verses)
    }
}

#if !QURAN_SYNC
protocol NoteEditorLegacyServicing {
    func setNote(_ note: String, verses: [AyahNumber], color: HighlightColor) async throws
    func removeNotes(with verses: [AyahNumber]) async throws
}

extension NoteService: NoteEditorLegacyServicing {}
#endif

private enum NoteEditorError: Error {
    case noVerses
}
