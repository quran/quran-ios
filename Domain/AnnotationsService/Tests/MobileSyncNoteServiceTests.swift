import MobileCore
import MobileCoreTestSupport
import QuranAnnotations
import QuranKit
import XCTest
@testable import AnnotationsService

final class MobileSyncNoteServiceTests: XCTestCase {
    private let database = MobileSyncTestDatabase.shared
    private var service: MobileSyncNoteService!

    override func setUp() async throws {
        try await super.setUp()
        try await database.reset()
        service = MobileSyncNoteService(quranDataService: database.quranDataService)
    }

    override func tearDown() async throws {
        try await database.reset()
        service = nil
        try await super.tearDown()
    }

    func test_createNote_persistsBodyAndRange() async throws {
        try await service.createNote(body: "Remember this", startAyah: ayah(1), endAyah: ayah(2))

        let note = try await storedNote()
        XCTAssertEqual(note.text, "Remember this")
        XCTAssertEqual(note.verses, [ayah(1), ayah(2)])
    }

    func test_updateNote_changesBodyAndKeepsRange() async throws {
        try await service.createNote(body: "Original", startAyah: ayah(1), endAyah: ayah(2))
        let original = try await storedNote()

        try await service.updateNote(original, body: "Updated")

        let updated = try await storedNote()
        XCTAssertEqual(updated.id, original.id)
        XCTAssertEqual(updated.text, "Updated")
        XCTAssertEqual(updated.verses, [ayah(1), ayah(2)])
    }

    func test_note_mapsEveryRangeOfAQuranComNote() throws {
        // The app creates notes with one range, so only a note synced from Quran.com has several.
        let synced = MobileSyncNote(
            id: "1",
            body: "On two passages",
            ranges: [range(2, 255, 2, 256), range(3, 18, 3, 18)],
            lastUpdated: Date(timeIntervalSince1970: 1)
        )

        let note = try XCTUnwrap(MobileSyncNoteService.note(from: synced, quran: .hafsMadani1405))

        XCTAssertEqual(note.verses, [verse(2, 255), verse(2, 256), verse(3, 18)])
    }

    func test_note_skipsNoteWithARangeTheQuranDoesNotHave() {
        let synced = MobileSyncNote(
            id: "1",
            body: "Broken range",
            ranges: [range(2, 255, 2, 255), range(1, 8, 1, 8)],
            lastUpdated: Date(timeIntervalSince1970: 1)
        )

        XCTAssertNil(MobileSyncNoteService.note(from: synced, quran: .hafsMadani1405))
    }

    func test_removeNote_deletesPersistedNote() async throws {
        try await service.createNote(body: "Delete me", startAyah: ayah(1), endAyah: ayah(1))
        let note = try await storedNote()

        try await service.removeNote(note)

        let deleted = expectation(description: "The database publishes the deletion")
        let observation = Task {
            for try await notes in service.notesSequence(quran: .hafsMadani1405) where notes.isEmpty {
                deleted.fulfill()
                return
            }
        }
        await fulfillment(of: [deleted], timeout: 2)
        observation.cancel()
    }

    func test_restoreNote_putsBackTextVersesAndModifiedDate() async throws {
        try await database.quranDataService.createNote(
            body: "Written long ago\nin two lines",
            startSura: 1,
            startAyah: 6,
            endSura: 2,
            endAyah: 2,
            timestamp: Date(timeIntervalSince1970: 1_600_000_000.123)
        )
        let original = try await storedNote()
        try await service.removeNote(original)

        try await service.restoreNote(original)

        let notes = try await storedNotes()
        XCTAssertEqual(notes.map(\.text), [original.text])
        XCTAssertEqual(notes.map(\.verses), [[verse(1, 6), verse(1, 7), verse(2, 1), verse(2, 2)]])
        XCTAssertEqual(notes.map(\.modifiedDate), [original.modifiedDate])
    }

    func test_canRestoreNote_onlyWithOneRange() {
        XCTAssertTrue(service.canRestoreNote(note(verses: [verse(1, 7), verse(2, 1)])))
        XCTAssertFalse(service.canRestoreNote(note(verses: [verse(2, 255), verse(3, 18)])))
    }

    func test_canRestoreNote_onlyWithinTheLengthCreateNoteAllows() async throws {
        // An emoji is two UTF-16 units.
        let allowed = ["123456", "1234😀", String(repeating: "a", count: 10000)]
        let rejected = ["12345", "  12345  ", "123😀", String(repeating: "a", count: 10001)]

        for text in allowed {
            XCTAssertTrue(service.canRestoreNote(note(text: text)), "\(text.count) characters")
            try await service.createNote(body: text, startAyah: ayah(1), endAyah: ayah(1))
        }
        for text in rejected {
            XCTAssertFalse(service.canRestoreNote(note(text: text)), "\(text.count) characters")
            do {
                try await service.createNote(body: text, startAyah: ayah(1), endAyah: ayah(1))
                XCTFail("Created a note of \(text.count) characters")
            } catch {
                XCTAssertTrue(error is TextLengthLimitError)
            }
        }
    }

    func test_createNote_throwsTextLengthLimitErrorForShortBody() async throws {
        await assertThrows(TextLengthLimitError(field: .noteBody, bound: .tooShort, limit: 6)) {
            try await service.createNote(body: " ab ", startAyah: ayah(1), endAyah: ayah(1))
        }

        let notes = try await storedNotes()
        XCTAssertTrue(notes.isEmpty)
    }

    func test_createNote_measuresBodyAsPlainText() async throws {
        // The server checks the length before it encodes `&` as `&amp;`.
        await assertThrows(TextLengthLimitError(field: .noteBody, bound: .tooLong, limit: 10000)) {
            try await service.createNote(body: String(repeating: "a", count: 10000) + "&", startAyah: ayah(1), endAyah: ayah(1))
        }

        try await service.createNote(body: String(repeating: "&", count: 10000), startAyah: ayah(1), endAyah: ayah(1))
        let note = try await storedNote()
        XCTAssertEqual(note.text, String(repeating: "&", count: 10000))
    }

    func test_updateNote_throwsTextLengthLimitErrorAndKeepsStoredBody() async throws {
        try await service.createNote(body: "Original", startAyah: ayah(1), endAyah: ayah(1))
        let original = try await storedNote()

        await assertThrows(TextLengthLimitError(field: .noteBody, bound: .tooLong, limit: 10000)) {
            try await service.updateNote(original, body: String(repeating: "a", count: 10001))
        }

        let stored = try await storedNote()
        XCTAssertEqual(stored.text, "Original")
    }

    private func assertThrows(
        _ expected: TextLengthLimitError,
        file: StaticString = #filePath,
        line: UInt = #line,
        _ operation: () async throws -> Void
    ) async {
        do {
            try await operation()
            XCTFail("Expected \(expected)", file: file, line: line)
        } catch {
            XCTAssertEqual(error as? TextLengthLimitError, expected, file: file, line: line)
        }
    }

    private func storedNotes() async throws -> [QuranAnnotations.Note] {
        var iterator = service.notesSequence(quran: .hafsMadani1405).makeAsyncIterator()
        return try await iterator.next() ?? []
    }

    private func storedNote() async throws -> QuranAnnotations.Note {
        var iterator = service.notesSequence(quran: .hafsMadani1405).makeAsyncIterator()
        let notes = try await iterator.next()
        return try XCTUnwrap(notes?.first)
    }

    private func note(text: String = "A note to restore", verses: Set<AyahNumber>? = nil) -> QuranAnnotations.Note {
        QuranAnnotations.Note(id: "note", text: text, verses: verses ?? [ayah(1)], modifiedDate: .distantPast)
    }

    private func range(_ startSura: Int, _ startAyah: Int, _ endSura: Int, _ endAyah: Int) -> MobileSyncNoteRange {
        MobileSyncNoteRange(startSura: startSura, startAyah: startAyah, endSura: endSura, endAyah: endAyah)
    }

    private func verse(_ sura: Int, _ ayah: Int) -> AyahNumber {
        AyahNumber(quran: .hafsMadani1405, sura: sura, ayah: ayah)!
    }

    private func ayah(_ number: Int) -> AyahNumber {
        AyahNumber(quran: .hafsMadani1405, sura: 1, ayah: number)!
    }
}
