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
class NoteEditorTestCase: XCTestCase {
    let database = MobileSyncTestDatabase.shared

    override func setUp() async throws {
        try await super.setUp()
        try await database.reset()
        SyncSignInNudgePreferences.shared.reset()
    }

    override func tearDown() async throws {
        SyncSignInNudgePreferences.shared.reset()
        try await database.reset()
        try await super.tearDown()
    }

    static let quran = Quran.hafsMadani1405

    static func ayah(_ number: Int) -> AyahNumber {
        AyahNumber(quran: quran, sura: 1, ayah: number)!
    }

    func ayah(_ number: Int) -> AyahNumber {
        Self.ayah(number)
    }

    func makeSUT(
        mode: NoteEditorMode,
        quranFileURL: URL = QuranResources.quranUthmaniV2Database
    ) -> (
        viewModel: NoteEditorViewModel,
        noteService: MobileSyncNoteService,
        analytics: AnalyticsLibrarySpy,
        listener: ListenerSpy,
        toasts: ToastSpy
    ) {
        let noteService = MobileSyncNoteService(quranDataService: database.quranDataService)
        let analytics = AnalyticsLibrarySpy()
        let listener = ListenerSpy()
        let toasts = ToastSpy()
        let viewModel = NoteEditorViewModel(
            noteService: noteService,
            analytics: analytics,
            mode: mode,
            textService: textService(quranFileURL: quranFileURL),
            signInNudge: makeSignInNudge(),
            showToast: { toasts.shown.append($0) }
        )
        viewModel.listener = listener
        return (viewModel, noteService, analytics, listener, toasts)
    }

    func makeSignInNudge() -> SyncSignInNudge {
        SyncSignInNudge(
            authenticationClient: AuthenticationClientFake(),
            analytics: AnalyticsLibrarySpy(),
            time: SystemTimeFake(),
            signInViewControllers: { [] }
        )
    }

    func syncedNote(
        localId: String = "note-1",
        body: String,
        verses: Set<AyahNumber>? = nil,
        modifiedDate: Date = Date(timeIntervalSince1970: 1)
    ) -> Note {
        Note(
            id: localId,
            text: body,
            verses: verses ?? [ayah(1), ayah(2)],
            modifiedDate: modifiedDate
        )
    }

    func createStoredNote(
        body: String,
        startAyah: AyahNumber? = nil,
        endAyah: AyahNumber? = nil
    ) async throws -> Note {
        let service = MobileSyncNoteService(quranDataService: database.quranDataService)
        try await service.createNote(
            body: body,
            startAyah: startAyah ?? ayah(1),
            endAyah: endAyah ?? ayah(2)
        )
        let notes = try await storedNotes()
        return try XCTUnwrap(notes.first)
    }

    func storedNotes() async throws -> [Note] {
        let service = MobileSyncNoteService(quranDataService: database.quranDataService)
        var iterator = service.notesSequence(quran: Self.quran).makeAsyncIterator()
        return try await iterator.next() ?? []
    }

    private func textService(quranFileURL: URL) -> QuranTextDataService {
        QuranTextDataService(
            databasesURL: URL(fileURLWithPath: "/tmp/unavailable-translations-database"),
            quranFileURL: quranFileURL
        )
    }
}

final class ToastSpy {
    var shown: [Toast] = []
}

final class ListenerSpy: NoteEditorListener {
    var didDismiss = false

    func dismissNoteEditor() {
        didDismiss = true
    }
}
