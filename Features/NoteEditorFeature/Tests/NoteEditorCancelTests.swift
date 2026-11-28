import Analytics
import AnalyticsFake
#if QURAN_SYNC
import AuthenticationClientFake
import FeaturesSupport
import Localization
import MobileSyncTestSupport
import SystemDependenciesFake
#endif
import QuranAnnotations
import QuranKit
import QuranResources
import QuranTextKit
import XCTest
@testable import AnnotationsService
@testable import NoorUI
@testable import NoteEditorFeature

@MainActor
final class NoteEditorCancelTests: NoteEditorTestCase {
    #if QURAN_SYNC
    func test_cancelWithoutChanges_dismissesWithoutSavingInSync() async throws {
        let note = try await createStoredNote(body: "Stored note")
        let sut = makeSyncSUT(mode: .edit(note))
        _ = try await sut.viewModel.fetchNote()

        XCTAssertFalse(sut.viewModel.hasUnsavedChanges)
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

    func test_cancelEditedNote_asksThenDiscardKeepsStoredNoteInSync() async throws {
        let note = try await createStoredNote(body: "Stored note")
        let sut = makeSyncSUT(mode: .edit(note))
        let editableNote = try await sut.viewModel.fetchNote()
        editableNote.note = "Updated note"

        XCTAssertTrue(sut.viewModel.hasUnsavedChanges)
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

    /// A swipe on unsaved text is blocked so it can ask to discard, instead of saving as it used to.
    func test_swipeWithChanges_isBlockedAndAsksInsteadOfSavingInSync() async throws {
        let note = try await createStoredNote(body: "Stored note")
        let sut = makeSyncSUT(mode: .edit(note))
        let editableNote = try await sut.viewModel.fetchNote()
        editableNote.note = "Updated note"

        XCTAssertFalse(sut.viewModel.allowsInteractiveDismissal)
        XCTAssertFalse(sut.viewModel.cancel())

        let notes = try await storedNotes()
        XCTAssertEqual(notes.map(\.text), ["Stored note"])
        XCTAssertFalse(sut.listener.didDismiss)
    }

    func test_canDeleteNote_onlyForSavedNotesInSync() {
        XCTAssertFalse(makeSyncSUT(mode: .create(verses: [ayah(1)])).viewModel.canDeleteNote)
        XCTAssertTrue(makeSyncSUT(mode: .edit(syncedNote(body: "Stored note"))).viewModel.canDeleteNote)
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

    func test_cancelEditedNote_asksThenDiscardSavesNothingInLegacy() async throws {
        let sut = makeLegacySUT(noteBody: "Stored note", color: .blue)
        let editableNote = try await sut.viewModel.fetchNote()
        editableNote.note = "Updated note"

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

    func test_swipeWithChanges_isBlockedAndAsksInsteadOfSavingInLegacy() async throws {
        let sut = makeLegacySUT(noteBody: "Stored note")
        let editableNote = try await sut.viewModel.fetchNote()
        editableNote.note = "Updated note"

        XCTAssertFalse(sut.viewModel.allowsInteractiveDismissal)
        XCTAssertFalse(sut.viewModel.cancel())

        XCTAssertTrue(sut.noteService.setNoteCalls.isEmpty)
        XCTAssertFalse(sut.listener.didDismiss)
    }

    func test_canDeleteNote_onlyForNotesWithSavedTextInLegacy() {
        XCTAssertFalse(makeLegacySUT(noteBody: "").viewModel.canDeleteNote)
        XCTAssertTrue(makeLegacySUT(noteBody: "Stored note").viewModel.canDeleteNote)
    } #endif
}
