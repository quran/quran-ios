import Combine
import XCTest
@testable import NoorUI
@testable import NoteEditorFeature

@MainActor
final class NoteEditorSavingTests: NoteEditorTestCase {
    func test_doneTwiceWhileSaving_createsOneNote() async throws {
        let sut = makeSUT(mode: .create(verses: [ayah(1)]))
        let editableNote = try await sut.viewModel.fetchNote()
        editableNote.note = "A new note"

        async let first = sut.viewModel.commitEditsAndExit(dismissOnSave: true)
        async let second = sut.viewModel.commitEditsAndExit(dismissOnSave: true)
        let results = await [first, second]

        XCTAssertEqual(results.filter { $0 }.count, 1)
        let notes = try await storedNotes()
        XCTAssertEqual(notes.map(\.text), ["A new note"])
    }

    func test_doneAgainWhileTheEditorCloses_createsOneNote() async throws {
        let sut = makeSUT(mode: .create(verses: [ayah(1)]))
        let editableNote = try await sut.viewModel.fetchNote()
        editableNote.note = "A new note"

        await sut.viewModel.commitEditsAndExit(dismissOnSave: true)
        await sut.viewModel.commitEditsAndExit(dismissOnSave: true)

        let notes = try await storedNotes()
        XCTAssertEqual(notes.count, 1)
    }

    func test_deleteWhileSaving_keepsTheSavedNote() async throws {
        let note = try await createStoredNote(body: "Stored note")
        let sut = makeSUT(mode: .edit(note))
        let editableNote = try await sut.viewModel.fetchNote()
        editableNote.note = "Updated note"
        var delete: Task<Void, Never>?
        let cancellable = sut.viewModel.$isSaving.filter { $0 }.first().sink { _ in
            delete = Task { await sut.viewModel.forceDelete() }
        }
        defer { cancellable.cancel() }

        let didSave = await sut.viewModel.commitEditsAndExit(dismissOnSave: true)
        await delete?.value

        XCTAssertNotNil(delete)
        XCTAssertTrue(didSave)
        let notes = try await storedNotes()
        XCTAssertEqual(notes.map(\.text), ["Updated note"])
    }

    func test_swipeDismissal_isBlockedWhileDeleting() async throws {
        let note = try await createStoredNote(body: "Stored note")
        let sut = makeSUT(mode: .edit(note))
        _ = try await sut.viewModel.fetchNote()
        var allowsDismissal: [Bool] = []
        let cancellable = sut.viewModel.$isSaving.sink { isSaving in
            if isSaving {
                Task { allowsDismissal.append(sut.viewModel.allowsInteractiveDismissal) }
            }
        }
        defer { cancellable.cancel() }

        await sut.viewModel.forceDelete()

        XCTAssertEqual(allowsDismissal, [false])
    }

    /// Updating a note that is gone, like one deleted on another device while the editor is open, throws.
    func test_failedSave_publishesTheErrorAndKeepsTheEditorOpenWithItsText() async throws {
        let note = try await createStoredNote(body: "Stored note")
        let sut = makeSUT(mode: .edit(note))
        let editableNote = try await sut.viewModel.fetchNote()
        editableNote.note = "Updated note"
        try await sut.noteService.removeNote(note)

        let didSave = await sut.viewModel.commitEditsAndExit(dismissOnSave: true)

        XCTAssertFalse(didSave)
        XCTAssertNotNil(sut.viewModel.error)
        XCTAssertNil(sut.viewModel.textLengthLimitError)
        XCTAssertFalse(sut.viewModel.isSaving)
        XCTAssertFalse(sut.listener.didDismiss)
        XCTAssertEqual(editableNote.note, "Updated note")
    }
}
