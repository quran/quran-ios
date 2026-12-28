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
import FeaturesSupport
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
    /// The user swiped the editor down, so it's already gone.
    func noteEditorDidDismissInteractively()
}

extension NoteEditorListener {
    public func noteEditorDidDismissInteractively() {}
}

@MainActor
final class NoteEditorViewModel {
    // MARK: Lifecycle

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

    // MARK: Internal

    static let minimumNoteBodyLength = 6

    weak var listener: NoteEditorListener?
    @Published private(set) var reading: Reading
    @Published private(set) var textLengthLimitError: TextLengthLimitError?
    /// Why saving or deleting failed, other than the note's length.
    @Published private(set) var error: Error?
    /// Whether Done or Delete is changing the stored note, so everything else waits for it.
    @Published private(set) var isSaving = false
    /// The note being edited, or nil until it loads.
    @Published private(set) var editableNote: EditableNote?

    /// Whether the note is being saved or deleted, or was and the editor is closing, so nothing else may start.
    var isBusy: Bool { isSaving || isFinished }

    /// The note's verses as runs of consecutive verses, known before the note loads.
    var ayahRanges: [ClosedRange<AyahNumber>] { verses.consecutiveRanges() }

    var minimumNoteBodyLength: Int { Self.minimumNoteBodyLength }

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
    var hasChanges: Bool {
        return hasTextChanges
    }

    /// Unsaved changes block swipe-to-dismiss so the swipe asks to discard them, like Cancel.
    var allowsInteractiveDismissal: Bool {
        !hasChanges && !isSaving
    }

    /// A new note is backed out of with Cancel, so only a saved note offers Delete.
    var canDeleteNote: Bool {
        if case .edit = mode {
            return true
        }
        return false
    }

    func fetchNote() async throws -> EditableNote {
        do {
            let versesText = try await getTextForVerses(verses)
            let ayahRanges = ayahRanges
            guard !ayahRanges.isEmpty else {
                throw NoteEditorError.noVerses
            }
            logger.info("NoteEditor: note loaded")
            let editableNote = EditableNote(
                ayahRanges: ayahRanges,
                ayahText: versesText,
                reading: reading,
                editedSince: editedSince,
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
        guard !isBusy else {
            return false
        }
        guard hasNoteText else {
            if dismissOnSave {
                listener?.dismissNoteEditor()
            }
            return dismissOnSave
        }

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
            logger.info("NoteEditor: note saved")
            if case .create = mode, let toast = await signInNudge.toast(after: .note) {
                showToast(toast)
            }
            if dismissOnSave {
                isFinished = true
                listener?.dismissNoteEditor()
            }
            return true
        } catch let error as TextLengthLimitError {
            logger.info("NoteEditor: note length rejected. Bound: \(error.bound), limit: \(error.limit)")
            textLengthLimitError = error
            return false
        } catch {
            crasher.recordError(error, reason: "Failed to set note")
            show(error)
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
        // Delete shows only for a saved note.
        guard case .edit(let note) = mode, !isBusy else {
            return
        }

        isSaving = true
        defer { isSaving = false }
        do {
            try await noteService.removeNote(note)
            logger.info("NoteEditor: notes removed")
            isFinished = true
            listener?.dismissNoteEditor()
        } catch {
            crasher.recordError(error, reason: "Failed to delete note")
            show(error)
        }
    }

    // MARK: Private

    private let noteService: MobileSyncNoteService
    private let analytics: AnalyticsLibrary
    private let mode: NoteEditorMode
    private let signInNudge: SyncSignInNudge
    /// Shows the sign-in reminder after a new note saves, before the editor closes.
    private let showToast: (Toast) -> Void
    private let textService: QuranTextDataService
    private let readingPreferences = ReadingPreferences.shared

    /// Whether the note was saved or deleted, so the editor is closing.
    private var isFinished = false
    private var cancellables: Set<AnyCancellable> = []

    private func show(_ error: Error) {
        guard !error.isCancelled else {
            return
        }
        self.error = error
    }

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

    private var verses: [AyahNumber] {
        switch mode {
        case .create(let verses):
            return verses
        case .edit(let note):
            return note.verses
        }
    }

    private var body: String {
        switch mode {
        case .create:
            return ""
        case .edit(let note):
            return note.text
        }
    }

    private var editedSince: String {
        switch mode {
        case .create:
            return ""
        case .edit(let note):
            return note.modifiedDate.timeAgo()
        }
    }

    private func getTextForVerses(_ verses: [AyahNumber]) async throws -> QuranText {
        try await textService.numberedArabicText(for: verses)
    }
}

private enum NoteEditorError: Error {
    case noVerses
}
