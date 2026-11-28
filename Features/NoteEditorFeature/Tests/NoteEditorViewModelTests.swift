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
final class NoteEditorViewModelTests: NoteEditorTestCase {
    #if QURAN_SYNC
    func test_newNoteSave_showsSignInToastWhenSignedOut() async throws {
        let sut = makeSyncSUT(mode: .create(verses: [ayah(1)]))
        let editableNote = try await sut.viewModel.fetchNote()
        editableNote.note = "A new note"

        await sut.viewModel.commitEditsAndExit(dismissOnSave: true)

        XCTAssertEqual(sut.toasts.shown.map(\.message.accessibilityText), [l("sync.nudge.note-saved")])
    }

    func test_rejectedNewNote_doesNotShowSignInToastOrUseAShow() async throws {
        let sut = makeSyncSUT(mode: .create(verses: [ayah(1)]))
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
        let sut = makeSyncSUT(mode: .edit(note))
        let editableNote = try await sut.viewModel.fetchNote()
        editableNote.note = "Updated note"

        await sut.viewModel.commitEditsAndExit(dismissOnSave: true)

        XCTAssertTrue(sut.toasts.shown.isEmpty)
    }

    func test_fetchNote_mapsSyncedEditNote() async throws {
        let note = syncedNote(body: "Stored note")
        let sut = makeSyncSUT(mode: .edit(note))

        let editableNote = try await sut.viewModel.fetchNote()

        XCTAssertFalse(editableNote.ayahText.text.isEmpty)
        XCTAssertTrue(editableNote.ayahText.text.contains("١"))
        XCTAssertEqual(editableNote.note, "Stored note")
        XCTAssertEqual(editableNote.selectedColor, .pink)
        XCTAssertEqual(editableNote.ayahRanges, [ayah(1) ... ayah(2)])
        XCTAssertFalse(editableNote.editedSince.isEmpty)
        XCTAssertFalse(sut.viewModel.showsColors)
        XCTAssertEqual(sut.viewModel.deleteConfirmationStyle, .syncedNote)
    }

    func test_fetchNote_footerShowsWhenSyncedNoteWasLastEdited() async throws {
        let lastEdited = Date().addingTimeInterval(-2 * 24 * 60 * 60)
        let sut = makeSyncSUT(mode: .edit(syncedNote(body: "Stored note", modifiedDate: lastEdited)))

        let editableNote = try await sut.viewModel.fetchNote()

        XCTAssertEqual(editableNote.editedSince, lastEdited.timeAgo())
        XCTAssertEqual(editableNote.metadataAccessibilityLabel, "Edited \(lastEdited.timeAgo()); 2 words")
    }

    func test_fetchNote_showsEveryRangeOfMultiRangeNote() async throws {
        let note = syncedNote(body: "Stored note", verses: [ayah(1), ayah(2), ayah(5)])
        let sut = makeSyncSUT(mode: .edit(note))

        let editableNote = try await sut.viewModel.fetchNote()

        XCTAssertEqual(editableNote.ayahRanges, [ayah(1) ... ayah(2), ayah(5) ... ayah(5)])
        let text = editableNote.ayahText.text
        XCTAssertTrue(text.contains("١") && text.contains("٢") && text.contains("٥"))
        XCTAssertFalse(text.contains("٣"))
    }

    func test_invalidShortNote_doesNotSaveOrDismissInSync() async throws {
        let sut = makeSyncSUT(mode: .edit(syncedNote(body: "Stored note")))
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
    func test_unchangedTooShortNote_closesWithoutSavingInSync() async throws {
        let sut = makeSyncSUT(mode: .edit(syncedNote(body: "Hi")))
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

    func test_emptyNote_doneDismissesWithoutSavingInSync() async throws {
        let sut = makeSyncSUT(mode: .create(verses: [ayah(1)]))
        _ = try await sut.viewModel.fetchNote()

        let didFinish = await sut.viewModel.commitEditsAndExit(dismissOnSave: true)

        XCTAssertTrue(sut.viewModel.canDismissNote)
        XCTAssertTrue(didFinish)
        let notes = try await storedNotes()
        XCTAssertTrue(notes.isEmpty)
        XCTAssertTrue(sut.listener.didDismiss)
    }

    func test_emptyNote_autoSaveDoesNotSaveOrDismissInSync() async throws {
        let sut = makeSyncSUT(mode: .create(verses: [ayah(1)]))
        _ = try await sut.viewModel.fetchNote()

        let didFinish = await sut.viewModel.commitEditsAndExit(dismissOnSave: false)

        XCTAssertFalse(didFinish)
        let notes = try await storedNotes()
        XCTAssertTrue(notes.isEmpty)
        XCTAssertFalse(sut.listener.didDismiss)
    }

    func test_validDoneSave_updatesSyncedNoteAndDismisses() async throws {
        let note = try await createStoredNote(body: "Stored note")
        let sut = makeSyncSUT(mode: .edit(note))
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
        let sut = makeSyncSUT(mode: .edit(note))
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

    func test_allowsInteractiveDismissal_onlyWithoutUnsavedChangesInSync() async throws {
        let empty = makeSyncSUT(mode: .create(verses: [ayah(1)]))
        _ = try await empty.viewModel.fetchNote()
        XCTAssertTrue(empty.viewModel.allowsInteractiveDismissal)

        let note = try await createStoredNote(body: "Stored note")
        let sut = makeSyncSUT(mode: .edit(note))
        let editableNote = try await sut.viewModel.fetchNote()
        XCTAssertTrue(sut.viewModel.allowsInteractiveDismissal)

        editableNote.note = "Updated note"
        XCTAssertFalse(sut.viewModel.allowsInteractiveDismissal)

        editableNote.note = "short"
        XCTAssertFalse(sut.viewModel.allowsInteractiveDismissal)
    }

    func test_validAutoSave_updatesSyncedNoteWithoutDismissing() async throws {
        let note = try await createStoredNote(body: "Stored note")
        let sut = makeSyncSUT(mode: .edit(note))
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
        let sut = makeSyncSUT(mode: .edit(note))
        _ = try await sut.viewModel.fetchNote()

        let didFinish = await sut.viewModel.commitEditsAndExit(dismissOnSave: true)
        let notes = try await storedNotes()

        XCTAssertTrue(didFinish)
        XCTAssertEqual(notes, [note])
        XCTAssertTrue(sut.analytics.events.isEmpty)
        XCTAssertTrue(sut.listener.didDismiss)
    }

    func test_createDelete_dismissesWithoutRemovingSyncedNote() async throws {
        let sut = makeSyncSUT(mode: .create(verses: [ayah(1)]))

        await sut.viewModel.forceDelete()

        let notes = try await storedNotes()
        XCTAssertTrue(notes.isEmpty)
        XCTAssertTrue(sut.listener.didDismiss)
    }

    func test_editDelete_removesSyncedNoteAndDismisses() async throws {
        let note = try await createStoredNote(body: "Stored note")
        let sut = makeSyncSUT(mode: .edit(note))

        await sut.viewModel.forceDelete()

        let notes = try await storedNotes()
        XCTAssertTrue(notes.isEmpty)
        XCTAssertTrue(sut.listener.didDismiss)
    }

    func test_createSave_usesSortedVerseRangeAndLogsSelectedVerseCount() async throws {
        let sut = makeSyncSUT(mode: .create(verses: [ayah(3), ayah(1)]))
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
        let sut = makeSyncSUT(mode: .edit(note))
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
    #else
    func test_fetchNote_mapsLegacyNote() async throws {
        let sut = makeLegacySUT(noteBody: "Stored note", color: .blue)

        let editableNote = try await sut.viewModel.fetchNote()

        XCTAssertFalse(editableNote.ayahText.text.isEmpty)
        XCTAssertTrue(editableNote.ayahText.text.contains("١"))
        XCTAssertEqual(editableNote.note, "Stored note")
        XCTAssertEqual(editableNote.selectedColor, .blue)
        XCTAssertEqual(editableNote.ayahRanges, [ayah(1) ... ayah(2)])
        XCTAssertFalse(editableNote.editedSince.isEmpty)
        XCTAssertTrue(sut.viewModel.showsColors)
        XCTAssertEqual(sut.viewModel.deleteConfirmationStyle, .note)
    }

    func test_fetchNote_footerShowsWhenLegacyNoteWasLastEdited() async throws {
        let lastEdited = Date().addingTimeInterval(-2 * 24 * 60 * 60)
        let sut = makeLegacySUT(noteBody: "Stored note", modifiedDate: lastEdited)

        let editableNote = try await sut.viewModel.fetchNote()

        XCTAssertEqual(editableNote.editedSince, lastEdited.timeAgo())
        XCTAssertEqual(editableNote.metadataAccessibilityLabel, "Edited \(lastEdited.timeAgo()); 2 words")
    }

    func test_invalidShortNote_doesNotSaveOrDismissInLegacy() async throws {
        let sut = makeLegacySUT(noteBody: "Stored note")
        let editableNote = try await sut.viewModel.fetchNote()
        editableNote.note = "short"

        let didSave = await sut.viewModel.commitEditsAndExit(dismissOnSave: true)

        XCTAssertFalse(sut.viewModel.canDismissNote)
        XCTAssertFalse(didSave)
        XCTAssertTrue(sut.noteService.setNoteCalls.isEmpty)
        XCTAssertFalse(sut.listener.didDismiss)
    }

    func test_unchangedTooShortNote_closesWithoutSavingInLegacy() async throws {
        let sut = makeLegacySUT(noteBody: "Hi")
        let editableNote = try await sut.viewModel.fetchNote()

        XCTAssertTrue(sut.viewModel.allowsInteractiveDismissal)
        let didFinish = await sut.viewModel.commitEditsAndExit(dismissOnSave: true)

        XCTAssertTrue(didFinish)
        XCTAssertTrue(sut.listener.didDismiss)
        XCTAssertTrue(sut.noteService.setNoteCalls.isEmpty)

        editableNote.note = "Hi!"
        XCTAssertFalse(sut.viewModel.canDismissNote)
    }

    func test_emptyNote_doneSavesLegacyHighlightColorAndDismisses() async throws {
        let sut = makeLegacySUT(noteBody: "", color: .blue)
        let editableNote = try await sut.viewModel.fetchNote()
        editableNote.selectedColor = .green

        let didFinish = await sut.viewModel.commitEditsAndExit(dismissOnSave: true)

        XCTAssertTrue(sut.viewModel.canDismissNote)
        XCTAssertTrue(didFinish)
        XCTAssertEqual(sut.noteService.setNoteCalls, [
            .init(note: "", verses: [ayah(1), ayah(2)], color: .green),
        ])
        XCTAssertTrue(sut.listener.didDismiss)
    }

    func test_emptyNote_autoSaveDoesNotSaveOrDismissInLegacy() async throws {
        let sut = makeLegacySUT(noteBody: "")
        _ = try await sut.viewModel.fetchNote()

        let didFinish = await sut.viewModel.commitEditsAndExit(dismissOnSave: false)

        XCTAssertFalse(didFinish)
        XCTAssertTrue(sut.noteService.setNoteCalls.isEmpty)
        XCTAssertFalse(sut.listener.didDismiss)
    }

    func test_validDoneSave_savesLegacyNoteAndDismisses() async throws {
        let sut = makeLegacySUT(noteBody: "Stored note", color: .blue)
        let editableNote = try await sut.viewModel.fetchNote()
        editableNote.note = "Updated note"
        editableNote.selectedColor = .green

        let didSave = await sut.viewModel.commitEditsAndExit(dismissOnSave: true)

        XCTAssertTrue(didSave)
        XCTAssertEqual(sut.noteService.setNoteCalls, [
            .init(note: "Updated note", verses: [ayah(1), ayah(2)], color: .green),
        ])
        XCTAssertTrue(sut.listener.didDismiss)
    }

    func test_validAutoSave_savesLegacyNoteWithoutDismissing() async throws {
        let sut = makeLegacySUT(noteBody: "Stored note")
        let editableNote = try await sut.viewModel.fetchNote()
        editableNote.note = "Updated note"

        let didSave = await sut.viewModel.commitEditsAndExit(dismissOnSave: false)

        XCTAssertTrue(didSave)
        XCTAssertTrue(sut.viewModel.canDismissNote)
        XCTAssertEqual(sut.noteService.setNoteCalls.count, 1)
        XCTAssertFalse(sut.listener.didDismiss)
    }

    func test_unchangedLegacyNote_dismissesWithoutSaving() async throws {
        let sut = makeLegacySUT(noteBody: "Stored note", color: .blue)
        _ = try await sut.viewModel.fetchNote()

        let didFinish = await sut.viewModel.commitEditsAndExit(dismissOnSave: true)

        XCTAssertTrue(didFinish)
        XCTAssertTrue(sut.noteService.setNoteCalls.isEmpty)
        XCTAssertTrue(sut.listener.didDismiss)
    }

    func test_allowsInteractiveDismissal_onlyWithoutUnsavedChangesInLegacy() async throws {
        let sut = makeLegacySUT(noteBody: "Stored note")
        let editableNote = try await sut.viewModel.fetchNote()
        XCTAssertTrue(sut.viewModel.allowsInteractiveDismissal)

        editableNote.note = "Updated note"
        XCTAssertFalse(sut.viewModel.allowsInteractiveDismissal)

        editableNote.note = "short"
        XCTAssertFalse(sut.viewModel.allowsInteractiveDismissal)
    }

    func test_delete_removesLegacyNoteVersesAndDismisses() async {
        let sut = makeLegacySUT(noteBody: "Stored note")

        await sut.viewModel.forceDelete()

        XCTAssertEqual(sut.noteService.removedVerses, [[ayah(1), ayah(2)]])
        XCTAssertTrue(sut.listener.didDismiss)
    }

    func test_legacyNote_derivesStartAndEndAyahFromPersistedVerses() {
        let note = Note(
            verses: [ayah(3), ayah(1)],
            modifiedDate: Date(timeIntervalSince1970: 1),
            text: "Stored note",
            color: .pink
        )

        XCTAssertEqual(note.startAyah, ayah(1))
        XCTAssertEqual(note.endAyah, ayah(3))
    }
    #endif
}
