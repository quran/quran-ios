import AnnotationsService
import Combine
import MobileCore
import MobileCoreTestSupport
import NoorUI
import QuranAnnotations
import QuranKit
import XCTest
@testable import NotesFeature

@MainActor
final class AyahNotesViewModelTests: XCTestCase {
    private let database = MobileSyncTestDatabase.shared
    private var noteService: MobileSyncNoteService!

    override func setUp() async throws {
        try await super.setUp()
        try await database.reset()
        noteService = MobileSyncNoteService(quranDataService: database.quranDataService)
    }

    override func tearDown() async throws {
        try await database.reset()
        noteService = nil
        try await super.tearDown()
    }

    func test_start_observesEveryNoteIntersectingTheSelectedAyahs() async throws {
        try await noteService.createNote(body: "First note", startAyah: ayah(1), endAyah: ayah(2))
        try await noteService.createNote(body: "Second", startAyah: ayah(2), endAyah: ayah(3))
        try await noteService.createNote(body: "Unrelated", startAyah: ayah(4), endAyah: ayah(4))
        let sut = makeSUT(verses: [ayah(2)])
        let observed = expectation(description: "Observes intersecting notes")
        var didFulfill = false
        let observation = sut.$notes.sink { notes in
            guard !didFulfill, Set(notes.map(\.text)) == ["First note", "Second"] else {
                return
            }
            didFulfill = true
            observed.fulfill()
        }

        let task = Task { await sut.start() }
        await fulfillment(of: [observed], timeout: 2)

        XCTAssertEqual(Set(sut.notes.map(\.text)), ["First note", "Second"])
        task.cancel()
        observation.cancel()
    }

    func test_deleteNote_removesOnlyTheSelectedNote() async throws {
        try await noteService.createNote(body: "Keep this note", startAyah: ayah(1), endAyah: ayah(1))
        try await noteService.createNote(body: "Delete", startAyah: ayah(1), endAyah: ayah(1))
        let notes = try await storedNotes()
        let noteToDelete = try XCTUnwrap(notes.first { $0.text == "Delete" })
        let sut = makeSUT(verses: [ayah(1)])
        let observed = expectation(description: "Observes notes before deletion")
        let observation = sut.$notes.sink { notes in
            if notes.contains(where: { $0.id == noteToDelete.id }) {
                observed.fulfill()
            }
        }
        let startTask = Task { await sut.start() }
        await fulfillment(of: [observed], timeout: 2)

        let operation = try XCTUnwrap(sut.deleteNote(noteToDelete))
        XCTAssertFalse(sut.notes.contains(where: { $0.id == noteToDelete.id }))
        _ = await operation()

        let remainingNotes = try await storedNotes()
        XCTAssertEqual(remainingNotes.map(\.text), ["Keep this note"])
        XCTAssertNil(sut.error)
        startTask.cancel()
        observation.cancel()
    }

    func test_undoAfterDeleting_restoresTheNote() async throws {
        try await noteService.createNote(body: "Delete then undo", startAyah: ayah(1), endAyah: ayah(2))
        let stored = try await storedNotes()
        let note = try XCTUnwrap(stored.first)
        let sut = makeSUT(verses: [ayah(1)])
        let task = Task { await sut.start() }
        defer { task.cancel() }
        await waitForNotes(["Delete then undo"], in: sut)
        let operation = try XCTUnwrap(sut.deleteNote(note))
        let deletionToast = await operation()
        let toast = try XCTUnwrap(deletionToast)
        await waitForNotes([], in: sut)

        toast.action?.handler()

        await waitForNotes(["Delete then undo"], in: sut)
        XCTAssertEqual(sut.notes.first?.verses, note.verses)
        XCTAssertEqual(sut.notes.first?.modifiedDate, note.modifiedDate)
        XCTAssertNil(sut.error)
    }

    func test_deletingANoteUndoCannotRestore_asksFirst() async throws {
        // Notes from before sync can be shorter than a new one.
        _ = try await database.quranDataService.importData(MobileSyncImportData(notes: [
            MobileSyncImportNote(body: "abc", startSura: 1, startAyah: 1, endSura: 1, endAyah: 1, lastUpdated: Date()),
        ]))
        let sut = makeSUT(verses: [ayah(1)])
        let task = Task { await sut.start() }
        defer { task.cancel() }
        await waitForNotes(["abc"], in: sut)
        let note = try XCTUnwrap(sut.notes.first)

        XCTAssertNil(sut.deleteNote(note))

        XCTAssertEqual(sut.notePendingDeletion, note)
        XCTAssertEqual(sut.notes, [note])
        let kept = try await storedNotes()
        XCTAssertEqual(kept, [note])

        await sut.deleteConfirmedNote(note)

        let remaining = try await storedNotes()
        XCTAssertTrue(remaining.isEmpty)
        XCTAssertNil(sut.error)
    }

    func test_hasLoadedNotes_onlyAfterTheDatabaseAnswers() async {
        let sut = makeSUT(verses: [ayah(1)])
        XCTAssertFalse(sut.hasLoadedNotes)
        let loaded = expectation(description: "Loads that there are no notes")
        let observation = sut.$hasLoadedNotes.filter { $0 }.first().sink { _ in loaded.fulfill() }

        let task = Task { await sut.start() }
        await fulfillment(of: [loaded], timeout: 2)

        XCTAssertTrue(sut.notes.isEmpty)
        task.cancel()
        observation.cancel()
    }

    /// Backing out of the sheet's first editor closes the sheet too when this is false.
    func test_hasStoredNotes_readsTheDatabaseRatherThanTheLoadedNotes() async throws {
        try await noteService.createNote(body: "On another ayah", startAyah: ayah(4), endAyah: ayah(4))
        let sut = makeSUT(verses: [ayah(1), ayah(2)])
        let hasNotesBefore = await sut.hasStoredNotes()
        XCTAssertFalse(hasNotesBefore)

        try await noteService.createNote(body: "Just saved", startAyah: ayah(2), endAyah: ayah(3))

        let hasNotesAfter = await sut.hasStoredNotes()
        XCTAssertTrue(hasNotesAfter)
        XCTAssertTrue(sut.notes.isEmpty)
    }

    private func waitForNotes(
        _ texts: [String],
        in sut: AyahNotesViewModel,
        file: StaticString = #filePath,
        line: UInt = #line
    ) async {
        let observed = expectation(description: "Shows \(texts)")
        let observation = sut.$notes.filter { $0.map(\.text) == texts }.first().sink { _ in observed.fulfill() }
        await fulfillment(of: [observed], timeout: 2)
        observation.cancel()
        XCTAssertEqual(sut.notes.map(\.text), texts, file: file, line: line)
    }

    private func makeSUT(verses: some Sequence<AyahNumber>) -> AyahNotesViewModel {
        AyahNotesViewModel(
            verses: Array(verses),
            noteService: noteService
        )
    }

    private func storedNotes() async throws -> [Note] {
        var iterator = noteService.notesSequence(quran: .hafsMadani1405).makeAsyncIterator()
        return try await iterator.next() ?? []
    }

    private func ayah(_ number: Int) -> AyahNumber {
        AyahNumber(quran: .hafsMadani1405, sura: 1, ayah: number)!
    }
}
