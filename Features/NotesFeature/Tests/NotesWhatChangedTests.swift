//
//  NotesWhatChangedTests.swift
//

import AnnotationsService
import AuthenticationClientFake
import HelpFeature
import MobileCore
import MobileCoreTestSupport
import QuranAnnotations
import QuranKit
import QuranTextKit
import XCTest
@testable import LegacyDataMigration
@testable import NotesFeature

/// Who sees the pointers to "what changed in 3.1" in the Notes tab, and what they open.
@MainActor
final class NotesWhatChangedTests: XCTestCase {
    // MARK: Internal

    override func setUp() async throws {
        try await super.setUp()
        try await database.reset()
        LegacyImportPreferences.reset()
        NotesPreferences.reset()
        highlightService = MobileSyncAyahHighlightService(quranDataService: database.quranDataService)
    }

    override func tearDown() async throws {
        try await database.reset()
        LegacyImportPreferences.reset()
        NotesPreferences.reset()
        highlightService = nil
        try await super.tearDown()
    }

    // MARK: The line under the list

    func test_line_takesOverOnceAnUpgraderRetiresTheCard() async throws {
        LegacyImportPreferences.shared.hadHighlights = true
        try await highlightService.setHighlight(.yellow, for: [ayah(2, 255)])
        let sut = makeSUT()
        let task = await start(sut, untilHighlightCount: 1)
        defer { task.cancel() }
        XCTAssertTrue(sut.showsHighlightsTip)
        XCTAssertFalse(sut.showsHighlightsMovedLine, "The card already says where highlights are")

        sut.dismissHighlightsTip()

        XCTAssertFalse(sut.showsHighlightsTip)
        XCTAssertTrue(sut.showsHighlightsMovedLine)
    }

    func test_line_staysOnLaterLaunches() async throws {
        LegacyImportPreferences.shared.hadHighlights = true
        NotesPreferences.shared.isHighlightsTipDismissed = true
        try await highlightService.setHighlight(.yellow, for: [ayah(2, 255)])
        let sut = makeSUT()

        let task = await start(sut, untilHighlightCount: 1)
        defer { task.cancel() }

        XCTAssertTrue(sut.showsHighlightsMovedLine)
    }

    func test_line_isNotForSomeoneWhoNeverHadHighlightsInNotes() async throws {
        NotesPreferences.shared.isHighlightsTipDismissed = true
        try await highlightService.setHighlight(.yellow, for: [ayah(2, 255)])
        let sut = makeSUT()

        let task = await start(sut, untilHighlightCount: 1)
        defer { task.cancel() }

        XCTAssertFalse(sut.showsHighlightsMovedLine)
    }

    func test_line_goesWithTheLastHighlight() async throws {
        LegacyImportPreferences.shared.hadHighlights = true
        NotesPreferences.shared.isHighlightsTipDismissed = true
        try await highlightService.setHighlight(.yellow, for: [ayah(2, 255)])
        let sut = makeSUT()
        let task = await start(sut, untilHighlightCount: 1)
        defer { task.cancel() }
        XCTAssertTrue(sut.showsHighlightsMovedLine)

        try await highlightService.removeHighlight(for: [ayah(2, 255)])

        await waitUntil { !sut.showsHighlightsMovedLine }
    }

    func test_line_leavesSearchResultsAlone() async throws {
        LegacyImportPreferences.shared.hadHighlights = true
        NotesPreferences.shared.isHighlightsTipDismissed = true
        try await highlightService.setHighlight(.yellow, for: [ayah(2, 255)])
        let sut = makeSUT()
        let task = await start(sut, untilHighlightCount: 1)
        defer { task.cancel() }
        XCTAssertTrue(sut.showsHighlightsMovedLine)

        sut.searchTerm = "mercy"
        XCTAssertFalse(sut.showsHighlightsMovedLine, "Search results end without the line")

        sut.searchTerm = "  "
        XCTAssertTrue(sut.showsHighlightsMovedLine, "Spaces are not a search")
    }

    // MARK: The empty state

    func test_emptyState_linksToWhatChanged_onlyForAnUpgrader() async throws {
        try await highlightService.setHighlight(.yellow, for: [ayah(2, 255)])
        let sut = makeSUT()
        let task = await start(sut, untilHighlightCount: 1)
        defer { task.cancel() }
        XCTAssertEqual(sut.highlightsSummary?.wereListedInNotes, false)

        LegacyImportPreferences.shared.hadHighlights = true

        await waitUntil { sut.highlightsSummary?.wereListedInNotes == true }
    }

    // MARK: The link

    func test_openWhatChanged_opensTheTopicAboutTheUpdate_andKeepsTheCard() async throws {
        LegacyImportPreferences.shared.hadHighlights = true
        try await highlightService.setHighlight(.yellow, for: [ayah(2, 255)])
        var opened: [HelpTopic] = []
        let sut = makeSUT(openHelp: { opened.append($0) })
        let task = await start(sut, untilHighlightCount: 1)
        defer { task.cancel() }

        sut.openWhatChanged()

        XCTAssertEqual(opened, [.bookmarksIn3_1])
        XCTAssertTrue(sut.showsHighlightsTip)
    }

    // MARK: Private

    private let database = MobileSyncTestDatabase.shared
    private var highlightService: MobileSyncAyahHighlightService!

    private func ayah(_ sura: Int, _ ayah: Int) -> AyahNumber {
        AyahNumber(quran: .hafsMadani1405, sura: sura, ayah: ayah)!
    }

    /// Starts observing and waits until the stored highlights arrive.
    private func start(_ sut: NotesViewModel, untilHighlightCount count: Int) async -> Task<Void, Never> {
        let task = Task { await sut.start() }
        await waitUntil { sut.highlights.count == count }
        return task
    }

    private func makeSUT(openHelp: @escaping (HelpTopic) -> Void = { _ in }) -> NotesViewModel {
        let unavailableDatabase = URL(fileURLWithPath: "/tmp/unavailable-quran-database")
        return NotesViewModel(
            authenticationClient: UnavailableAuthenticationClient(),
            quranDataService: database.quranDataService,
            noteService: MobileSyncNoteService(quranDataService: database.quranDataService),
            ayahHighlightService: highlightService,
            textService: QuranTextDataService(
                databasesURL: unavailableDatabase,
                quranFileURL: unavailableDatabase
            ),
            textRetriever: ShareableVerseTextRetriever(
                databasesURL: unavailableDatabase,
                quranFileURL: unavailableDatabase
            ),
            navigateTo: { _ in },
            editNote: { _ in },
            showHighlights: {},
            openHelp: openHelp
        )
    }

    private func waitUntil(
        timeoutIterations: Int = 1000,
        condition: @escaping @MainActor () -> Bool,
        file: StaticString = #filePath,
        line: UInt = #line
    ) async {
        for _ in 0 ..< timeoutIterations {
            if condition() {
                return
            }
            await Task.yield()
        }
        XCTFail("Condition was not met in time", file: file, line: line)
    }
}
