import Combine
import XCTest
@testable import NoorUI
@testable import NoteEditorFeature

@MainActor
final class NoteEditorCancelTests: NoteEditorTestCase {
    #if QURAN_SYNC
    func test_cancelWithoutChanges_dismissesWithoutSavingInSync() async throws {
        let note = try await createStoredNote(body: "Stored note")
        let sut = makeSyncSUT(mode: .edit(note))
        _ = try await sut.viewModel.fetchNote()

        XCTAssertFalse(sut.viewModel.hasChanges)
        XCTAssertTrue(sut.viewModel.allowsInteractiveDismissal)
        XCTAssertTrue(sut.viewModel.cancel())

        XCTAssertTrue(sut.listener.didDismiss)
        let notes = try await storedNotes()
        XCTAssertEqual(notes, [note])
        XCTAssertTrue(sut.analytics.events.isEmpty)
    }

    func test_cancelEmptyNewNote_dismissesWithoutCreatingInSync() async throws {
        let sut = makeSyncSUT(mode: .create(verses: [ayah(1)]))
        _ = try await sut.viewModel.fetchNote()

        XCTAssertTrue(sut.viewModel.cancel())

        XCTAssertTrue(sut.listener.didDismiss)
        let notes = try await storedNotes()
        XCTAssertTrue(notes.isEmpty)
    }

    func test_whitespaceInNewNote_isNotAChangeInSync() async throws {
        let sut = makeSyncSUT(mode: .create(verses: [ayah(1)]))
        let editableNote = try await sut.viewModel.fetchNote()
        editableNote.note = "  \n "

        XCTAssertFalse(sut.viewModel.hasChanges)
        XCTAssertTrue(sut.viewModel.allowsInteractiveDismissal)
        XCTAssertTrue(sut.viewModel.cancel())
        XCTAssertTrue(sut.listener.didDismiss)
    }

    /// Cancel and a blocked swipe both ask first; Discard then leaves the stored note as it was.
    func test_cancelEditedNote_blocksSwipeAndAsksThenDiscardKeepsStoredNoteInSync() async throws {
        let note = try await createStoredNote(body: "Stored note")
        let sut = makeSyncSUT(mode: .edit(note))
        let editableNote = try await sut.viewModel.fetchNote()
        editableNote.note = "Updated note"

        XCTAssertTrue(sut.viewModel.hasChanges)
        XCTAssertFalse(sut.viewModel.allowsInteractiveDismissal)
        XCTAssertFalse(sut.viewModel.cancel())
        XCTAssertFalse(sut.listener.didDismiss)

        sut.viewModel.discardChangesAndExit()

        XCTAssertTrue(sut.listener.didDismiss)
        let notes = try await storedNotes()
        XCTAssertEqual(notes, [note])
        XCTAssertTrue(sut.analytics.events.isEmpty)
    }

    func test_cancelTypedNewNote_asksThenDiscardCreatesNothingInSync() async throws {
        let sut = makeSyncSUT(mode: .create(verses: [ayah(1)]))
        let editableNote = try await sut.viewModel.fetchNote()
        editableNote.note = "A new note"

        XCTAssertFalse(sut.viewModel.cancel())
        XCTAssertFalse(sut.listener.didDismiss)

        sut.viewModel.discardChangesAndExit()

        XCTAssertTrue(sut.listener.didDismiss)
        let notes = try await storedNotes()
        XCTAssertTrue(notes.isEmpty)
        XCTAssertTrue(sut.toasts.shown.isEmpty)
    }

    func test_canDeleteNote_onlyForSavedNotesInSync() {
        XCTAssertFalse(makeSyncSUT(mode: .create(verses: [ayah(1)])).viewModel.canDeleteNote)
        XCTAssertTrue(makeSyncSUT(mode: .edit(syncedNote(body: "Stored note"))).viewModel.canDeleteNote)
    }

    func test_isSaving_onlyWhileDoneSaves() async throws {
        let sut = makeSyncSUT(mode: .create(verses: [ayah(1)]))
        let editableNote = try await sut.viewModel.fetchNote()
        editableNote.note = "A new note"
        var states: [Bool] = []
        let cancellable = sut.viewModel.$isSaving.sink { states.append($0) }

        await sut.viewModel.commitEditsAndExit(dismissOnSave: true)

        cancellable.cancel()
        XCTAssertEqual(states, [false, true, false])
    }
    #else
    func test_cancelWithoutChanges_dismissesWithoutSavingInLegacy() async throws {
        let sut = makeLegacySUT(noteBody: "Stored note")
        _ = try await sut.viewModel.fetchNote()

        XCTAssertTrue(sut.viewModel.cancel())

        XCTAssertTrue(sut.listener.didDismiss)
        XCTAssertTrue(sut.noteService.setNoteCalls.isEmpty)
        XCTAssertTrue(sut.noteService.removedVerses.isEmpty)
    }

    /// Cancel and a blocked swipe both ask first; Discard then saves nothing.
    func test_cancelEditedNote_blocksSwipeAndAsksThenDiscardSavesNothingInLegacy() async throws {
        let sut = makeLegacySUT(noteBody: "Stored note", color: .blue)
        let editableNote = try await sut.viewModel.fetchNote()
        editableNote.note = "Updated note"

        XCTAssertFalse(sut.viewModel.allowsInteractiveDismissal)
        XCTAssertFalse(sut.viewModel.cancel())
        XCTAssertFalse(sut.listener.didDismiss)

        sut.viewModel.discardChangesAndExit()

        XCTAssertTrue(sut.listener.didDismiss)
        XCTAssertTrue(sut.noteService.setNoteCalls.isEmpty)
    }

    /// The highlight that opening the editor added stays, as it does when Done closes an empty note,
    /// and Cancel doesn't save the new color.
    func test_cancelNewNoteWithNewColor_asksThenDiscardKeepsHighlightAsItWasInLegacy() async throws {
        let sut = makeLegacySUT(noteBody: "", color: .blue)
        let editableNote = try await sut.viewModel.fetchNote()
        editableNote.selectedColor = .green

        XCTAssertFalse(sut.viewModel.cancel())
        sut.viewModel.discardChangesAndExit()

        XCTAssertTrue(sut.listener.didDismiss)
        XCTAssertTrue(sut.noteService.setNoteCalls.isEmpty)
        XCTAssertTrue(sut.noteService.removedVerses.isEmpty)
    }

    func test_whitespaceInEmptyNote_isNotAChangeInLegacy() async throws {
        let sut = makeLegacySUT(noteBody: "")
        let editableNote = try await sut.viewModel.fetchNote()
        editableNote.note = "   "

        XCTAssertFalse(sut.viewModel.hasChanges)
        XCTAssertTrue(sut.viewModel.cancel())
    }

    /// Delete stays for a highlight without text, so the editor can still remove it.
    func test_canDeleteNote_evenWithoutTextInLegacy() async {
        let sut = makeLegacySUT(noteBody: "")
        XCTAssertTrue(sut.viewModel.canDeleteNote)
        XCTAssertTrue(makeLegacySUT(noteBody: "Stored note").viewModel.canDeleteNote)

        await sut.viewModel.forceDelete()

        XCTAssertEqual(sut.noteService.removedVerses, [[ayah(1), ayah(2)]])
        XCTAssertTrue(sut.listener.didDismiss)
    }
    #endif
}
