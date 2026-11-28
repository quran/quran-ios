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
class NoteEditorTestCase: XCTestCase {
    #if QURAN_SYNC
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

    #endif

    static let quran = Quran.hafsMadani1405

    static func ayah(_ number: Int) -> AyahNumber {
        AyahNumber(quran: quran, sura: 1, ayah: number)!
    }

    func ayah(_ number: Int) -> AyahNumber {
        Self.ayah(number)
    }

    #if QURAN_SYNC
    func makeSyncSUT(
        mode: NoteEditorMode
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
            textService: textService,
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
    #else
    func makeLegacySUT(
        noteBody: String,
        color: HighlightColor = .pink,
        modifiedDate: Date = Date(timeIntervalSince1970: 1)
    ) -> (viewModel: NoteEditorViewModel, noteService: LegacyNoteServiceFake, listener: ListenerSpy) {
        let noteService = LegacyNoteServiceFake()
        let listener = ListenerSpy()
        let note = Note(
            verses: [ayah(2), ayah(1)],
            modifiedDate: modifiedDate,
            text: noteBody,
            color: color
        )
        let viewModel = NoteEditorViewModel(
            noteService: noteService,
            note: note,
            textService: textService
        )
        viewModel.listener = listener
        return (viewModel, noteService, listener)
    }
    #endif

    var textService: QuranTextDataService {
        QuranTextDataService(
            databasesURL: URL(fileURLWithPath: "/tmp/unavailable-translations-database"),
            quranFileURL: QuranResources.quranUthmaniV2Database
        )
    }
}

#if QURAN_SYNC
final class ToastSpy {
    var shown: [Toast] = []
}
#endif

final class ListenerSpy: NoteEditorListener {
    var didDismiss = false

    func dismissNoteEditor() {
        didDismiss = true
    }
}

#if !QURAN_SYNC
final class LegacyNoteServiceFake: NoteEditorLegacyServicing {
    struct SetNoteCall: Equatable {
        let note: String
        let verses: [AyahNumber]
        let color: HighlightColor
    }

    private(set) var setNoteCalls: [SetNoteCall] = []
    private(set) var removedVerses: [[AyahNumber]] = []

    func setNote(_ note: String, verses: [AyahNumber], color: HighlightColor) async throws {
        setNoteCalls.append(.init(note: note, verses: verses, color: color))
    }

    func removeNotes(with verses: [AyahNumber]) async throws {
        removedVerses.append(verses.sorted())
    }
}
#endif
