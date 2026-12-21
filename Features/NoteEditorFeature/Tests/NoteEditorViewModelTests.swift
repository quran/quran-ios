import Analytics
import AnalyticsFake
import AuthenticationClientFake
import FeaturesSupport
import Localization
import MobileCoreTestSupport
import QuranAnnotations
import QuranKit
import QuranResources
import QuranTextKit
import SystemDependenciesFake
import XCTest
@testable import AnnotationsService
@testable import NoorUI
@testable import NoteEditorFeature

@MainActor
final class NoteEditorViewModelTests: NoteEditorTestCase {
    func test_newNoteSave_showsSignInToastWhenSignedOut() async throws {
        let sut = makeSUT(mode: .create(verses: [ayah(1)]))
        let editableNote = try await sut.viewModel.fetchNote()
        editableNote.note = "A new note"

        await sut.viewModel.commitEditsAndExit(dismissOnSave: true)

        XCTAssertEqual(sut.toasts.shown.map(\.message.accessibilityText), [l("sync.nudge.note-saved")])
    }

    func test_rejectedNewNote_doesNotShowSignInToastOrUseAShow() async throws {
        let sut = makeSUT(mode: .create(verses: [ayah(1)]))
        let editableNote = try await sut.viewModel.fetchNote()
        editableNote.note = String(repeating: "a", count: 10001)

        await sut.viewModel.commitEditsAndExit(dismissOnSave: true)

        XCTAssertNotNil(sut.viewModel.textLengthLimitError)
        XCTAssertTrue(sut.toasts.shown.isEmpty)
        let nextToast = await makeSignInNudge().toast(after: .note)
        XCTAssertNotNil(nextToast)
    }

    func test_editedNoteSave_doesNotShowSignInToast() async throws {
        let note = try await createStoredNote(body: "Stored note")
        let sut = makeSUT(mode: .edit(note))
        let editableNote = try await sut.viewModel.fetchNote()
        editableNote.note = "Updated note"

        await sut.viewModel.commitEditsAndExit(dismissOnSave: true)

        XCTAssertTrue(sut.toasts.shown.isEmpty)
    }

    func test_fetchNote_mapsSyncedEditNote() async throws {
        let note = syncedNote(body: "Stored note")
        let sut = makeSUT(mode: .edit(note))

        let editableNote = try await sut.viewModel.fetchNote()

        XCTAssertFalse(editableNote.ayahText.text.isEmpty)
        XCTAssertTrue(editableNote.ayahText.text.contains("١"))
        XCTAssertEqual(editableNote.note, "Stored note")
        XCTAssertEqual(editableNote.ayahRanges, [ayah(1) ... ayah(2)])
        XCTAssertFalse(editableNote.editedSince.isEmpty)
    }

    func test_fetchNote_footerShowsWhenSyncedNoteWasLastEdited() async throws {
        let lastEdited = Date().addingTimeInterval(-2 * 24 * 60 * 60)
        let sut = makeSUT(mode: .edit(syncedNote(body: "Stored note", modifiedDate: lastEdited)))

        let editableNote = try await sut.viewModel.fetchNote()

        XCTAssertEqual(editableNote.editedSince, lastEdited.timeAgo())
        XCTAssertEqual(editableNote.metadataAccessibilityLabel, "Edited \(lastEdited.timeAgo()); 2 words")
    }

    func test_fetchNote_showsEveryRangeOfMultiRangeNote() async throws {
        let note = syncedNote(body: "Stored note", verses: [ayah(1), ayah(2), ayah(5)])
        let sut = makeSUT(mode: .edit(note))

        let editableNote = try await sut.viewModel.fetchNote()

        XCTAssertEqual(editableNote.ayahRanges, [ayah(1) ... ayah(2), ayah(5) ... ayah(5)])
        let text = editableNote.ayahText.text
        XCTAssertTrue(text.contains("١") && text.contains("٢") && text.contains("٥"))
        XCTAssertFalse(text.contains("٣"))
    }

    func test_invalidShortNote_doesNotSaveOrDismiss() async throws {
        let sut = makeSUT(mode: .edit(syncedNote(body: "Stored note")))
        let editableNote = try await sut.viewModel.fetchNote()
        editableNote.note = "short"

        let didSave = await sut.viewModel.commitEditsAndExit(dismissOnSave: true)

        XCTAssertFalse(sut.viewModel.canDismissNote)
        XCTAssertFalse(didSave)
        let notes = try await storedNotes()
        XCTAssertTrue(notes.isEmpty)
        XCTAssertFalse(sut.listener.didDismiss)
    }

    /// A note too short to sync, opened to fix it, closes as it is until it's changed.
    func test_unchangedTooShortNote_closesWithoutSaving() async throws {
        let sut = makeSUT(mode: .edit(syncedNote(body: "Hi")))
        let editableNote = try await sut.viewModel.fetchNote()

        XCTAssertTrue(sut.viewModel.canDismissNote)
        XCTAssertTrue(sut.viewModel.allowsInteractiveDismissal)
        let didFinish = await sut.viewModel.commitEditsAndExit(dismissOnSave: true)

        XCTAssertTrue(didFinish)
        XCTAssertTrue(sut.listener.didDismiss)
        XCTAssertNil(sut.viewModel.textLengthLimitError)
        XCTAssertTrue(sut.analytics.events.isEmpty)
        let notes = try await storedNotes()
        XCTAssertTrue(notes.isEmpty)

        editableNote.note = "Hi!"
        XCTAssertFalse(sut.viewModel.canDismissNote)
        XCTAssertFalse(sut.viewModel.allowsInteractiveDismissal)
    }

    func test_emptyNote_doneDismissesWithoutSaving() async throws {
        let sut = makeSUT(mode: .create(verses: [ayah(1)]))
        _ = try await sut.viewModel.fetchNote()

        let didFinish = await sut.viewModel.commitEditsAndExit(dismissOnSave: true)

        XCTAssertTrue(sut.viewModel.canDismissNote)
        XCTAssertTrue(didFinish)
        let notes = try await storedNotes()
        XCTAssertTrue(notes.isEmpty)
        XCTAssertTrue(sut.listener.didDismiss)
    }

    func test_emptyNote_autoSaveDoesNotSaveOrDismiss() async throws {
        let sut = makeSUT(mode: .create(verses: [ayah(1)]))
        _ = try await sut.viewModel.fetchNote()

        let didFinish = await sut.viewModel.commitEditsAndExit(dismissOnSave: false)

        XCTAssertFalse(didFinish)
        let notes = try await storedNotes()
        XCTAssertTrue(notes.isEmpty)
        XCTAssertFalse(sut.listener.didDismiss)
    }

    func test_validDoneSave_updatesSyncedNoteAndDismisses() async throws {
        let note = try await createStoredNote(body: "Stored note")
        let sut = makeSUT(mode: .edit(note))
        let editableNote = try await sut.viewModel.fetchNote()
        editableNote.note = "Updated note"

        let didSave = await sut.viewModel.commitEditsAndExit(dismissOnSave: true)

        XCTAssertTrue(didSave)
        let notes = try await storedNotes()
        let stored = try XCTUnwrap(notes.first)
        XCTAssertEqual(stored.id, note.id)
        XCTAssertEqual(stored.text, "Updated note")
        XCTAssertEqual(sut.analytics.events, [.init(name: "UpdateNoteVersesNum", value: "2")])
        XCTAssertTrue(sut.listener.didDismiss)
    }

    func test_tooLongNote_keepsEditorOpenWithTextAndReportsLimit() async throws {
        let note = try await createStoredNote(body: "Stored note")
        let sut = makeSUT(mode: .edit(note))
        let editableNote = try await sut.viewModel.fetchNote()
        let longText = String(repeating: "a", count: 10001)
        editableNote.note = longText

        let didSave = await sut.viewModel.commitEditsAndExit(dismissOnSave: true)

        XCTAssertFalse(didSave)
        XCTAssertEqual(
            sut.viewModel.textLengthLimitError,
            TextLengthLimitError(field: .noteBody, bound: .tooLong, limit: 10000)
        )
        XCTAssertEqual(editableNote.note, longText)
        XCTAssertFalse(sut.listener.didDismiss)
        XCTAssertFalse(sut.viewModel.allowsInteractiveDismissal)
        let notes = try await storedNotes()
        XCTAssertEqual(notes.map(\.text), ["Stored note"])
    }

    func test_allowsInteractiveDismissal_onlyWithoutUnsavedChanges() async throws {
        let empty = makeSUT(mode: .create(verses: [ayah(1)]))
        _ = try await empty.viewModel.fetchNote()
        XCTAssertTrue(empty.viewModel.allowsInteractiveDismissal)

        let note = try await createStoredNote(body: "Stored note")
        let sut = makeSUT(mode: .edit(note))
        let editableNote = try await sut.viewModel.fetchNote()
        XCTAssertTrue(sut.viewModel.allowsInteractiveDismissal)

        editableNote.note = "Updated note"
        XCTAssertFalse(sut.viewModel.allowsInteractiveDismissal)

        editableNote.note = "short"
        XCTAssertFalse(sut.viewModel.allowsInteractiveDismissal)
    }

    func test_validAutoSave_updatesSyncedNoteWithoutDismissing() async throws {
        let note = try await createStoredNote(body: "Stored note")
        let sut = makeSUT(mode: .edit(note))
        let editableNote = try await sut.viewModel.fetchNote()
        editableNote.note = "Updated note"

        let didSave = await sut.viewModel.commitEditsAndExit(dismissOnSave: false)

        XCTAssertTrue(didSave)
        XCTAssertTrue(sut.viewModel.canDismissNote)
        let notes = try await storedNotes()
        XCTAssertEqual(notes.map(\.text), ["Updated note"])
        XCTAssertFalse(sut.listener.didDismiss)
    }

    func test_unchangedSyncedNote_dismissesWithoutSaving() async throws {
        let note = try await createStoredNote(body: "Stored note")
        let sut = makeSUT(mode: .edit(note))
        _ = try await sut.viewModel.fetchNote()

        let didFinish = await sut.viewModel.commitEditsAndExit(dismissOnSave: true)
        let notes = try await storedNotes()

        XCTAssertTrue(didFinish)
        XCTAssertEqual(notes, [note])
        XCTAssertTrue(sut.analytics.events.isEmpty)
        XCTAssertTrue(sut.listener.didDismiss)
    }

    func test_editDelete_removesSyncedNoteAndDismisses() async throws {
        let note = try await createStoredNote(body: "Stored note")
        let sut = makeSUT(mode: .edit(note))

        await sut.viewModel.forceDelete()

        let notes = try await storedNotes()
        XCTAssertTrue(notes.isEmpty)
        XCTAssertTrue(sut.listener.didDismiss)
    }

    func test_createSave_usesSortedVerseRangeAndLogsSelectedVerseCount() async throws {
        let sut = makeSUT(mode: .create(verses: [ayah(3), ayah(1)]))
        let editableNote = try await sut.viewModel.fetchNote()
        editableNote.note = "Created note"

        let didSave = await sut.viewModel.commitEditsAndExit(dismissOnSave: true)

        XCTAssertTrue(didSave)
        let notes = try await storedNotes()
        let stored = try XCTUnwrap(notes.first)
        XCTAssertEqual(stored.text, "Created note")
        XCTAssertEqual(stored.startAyah, ayah(1))
        XCTAssertEqual(stored.endAyah, ayah(3))
        XCTAssertEqual(sut.analytics.events, [.init(name: "UpdateNoteVersesNum", value: "2")])
        XCTAssertTrue(sut.listener.didDismiss)
    }

    func test_editSave_usesSyncedNoteVerseRangeAndLogsRangeVerseCount() async throws {
        let note = try await createStoredNote(body: "Stored note", startAyah: ayah(1), endAyah: ayah(3))
        let sut = makeSUT(mode: .edit(note))
        let editableNote = try await sut.viewModel.fetchNote()
        editableNote.note = "Updated note"

        let didSave = await sut.viewModel.commitEditsAndExit(dismissOnSave: true)

        XCTAssertTrue(didSave)
        let notes = try await storedNotes()
        let stored = try XCTUnwrap(notes.first)
        XCTAssertEqual(stored.id, note.id)
        XCTAssertEqual(stored.text, "Updated note")
        XCTAssertEqual(stored.startAyah, ayah(1))
        XCTAssertEqual(stored.endAyah, ayah(3))
        XCTAssertEqual(sut.analytics.events, [.init(name: "UpdateNoteVersesNum", value: "3")])
    }
}
