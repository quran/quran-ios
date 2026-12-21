import Combine
import XCTest
@testable import NoorUI
@testable import NoteEditorFeature

@MainActor
final class NoteEditorCancelTests: NoteEditorTestCase {
    func test_cancelWithoutChanges_dismissesWithoutSaving() async throws {
        let note = try await createStoredNote(body: "Stored note")
        let sut = makeSUT(mode: .edit(note))
        _ = try await sut.viewModel.fetchNote()

        XCTAssertFalse(sut.viewModel.hasChanges)
        XCTAssertTrue(sut.viewModel.allowsInteractiveDismissal)
        XCTAssertTrue(sut.viewModel.cancel())

        XCTAssertTrue(sut.listener.didDismiss)
        let notes = try await storedNotes()
        XCTAssertEqual(notes, [note])
        XCTAssertTrue(sut.analytics.events.isEmpty)
    }

    func test_cancelEmptyNewNote_dismissesWithoutCreating() async throws {
        let sut = makeSUT(mode: .create(verses: [ayah(1)]))
        _ = try await sut.viewModel.fetchNote()

        XCTAssertTrue(sut.viewModel.cancel())

        XCTAssertTrue(sut.listener.didDismiss)
        let notes = try await storedNotes()
        XCTAssertTrue(notes.isEmpty)
    }

    func test_whitespaceInNewNote_isNotAChange() async throws {
        let sut = makeSUT(mode: .create(verses: [ayah(1)]))
        let editableNote = try await sut.viewModel.fetchNote()
        editableNote.note = "  \n "

        XCTAssertFalse(sut.viewModel.hasChanges)
        XCTAssertTrue(sut.viewModel.allowsInteractiveDismissal)
        XCTAssertTrue(sut.viewModel.cancel())
        XCTAssertTrue(sut.listener.didDismiss)
    }

    /// Cancel and a blocked swipe both ask first; Discard then leaves the stored note as it was.
    func test_cancelEditedNote_blocksSwipeAndAsksThenDiscardKeepsStoredNote() async throws {
        let note = try await createStoredNote(body: "Stored note")
        let sut = makeSUT(mode: .edit(note))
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

    func test_cancelTypedNewNote_asksThenDiscardCreatesNothing() async throws {
        let sut = makeSUT(mode: .create(verses: [ayah(1)]))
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

    func test_canDeleteNote_onlyForSavedNotes() {
        XCTAssertFalse(makeSUT(mode: .create(verses: [ayah(1)])).viewModel.canDeleteNote)
        XCTAssertTrue(makeSUT(mode: .edit(syncedNote(body: "Stored note"))).viewModel.canDeleteNote)
    }

    func test_isSaving_onlyWhileDoneSaves() async throws {
        let sut = makeSUT(mode: .create(verses: [ayah(1)]))
        let editableNote = try await sut.viewModel.fetchNote()
        editableNote.note = "A new note"
        var states: [Bool] = []
        let cancellable = sut.viewModel.$isSaving.sink { states.append($0) }

        await sut.viewModel.commitEditsAndExit(dismissOnSave: true)

        cancellable.cancel()
        XCTAssertEqual(states, [false, true, false])
    }
}
