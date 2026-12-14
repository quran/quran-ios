#if QURAN_SYNC
import AnalyticsFake
import AnnotationsService
import Foundation
import MobileSync
import MobileSyncTestSupport
import QuranAnnotations
import QuranKit
import QuranTextKit
import UIKit
import XCTest
@testable import AyahMenuFeature

@MainActor
final class AyahMenuHighlightTests: XCTestCase {
    private let database = MobileSyncTestDatabase.shared

    override func setUp() async throws {
        try await super.setUp()
        try await database.reset()
    }

    override func tearDown() async throws {
        try await database.reset()
        try await super.tearDown()
    }

    // MARK: - Highlight

    func test_highlight_storesTheColorForEverySelectedAyah() async throws {
        let sut = makeSUT()

        await sut.highlight(color: .green)

        let stored = try await storedHighlights()
        XCTAssertEqual(stored, [verses[0]: .green, verses[1]: .green])
    }

    func test_highlight_logsTheHighlightedVerseCount() async {
        let analytics = AnalyticsLibrarySpy()
        let sut = makeSUT(analytics: analytics)

        await sut.highlight(color: .green)

        XCTAssertEqual(analytics.events, [.init(name: "HighlightVersesNum", value: "2")])
    }

    func test_highlight_dismissesTheMenuBeforeWriting() async {
        let analytics = AnalyticsLibrarySpy()
        let sut = makeSUT(analytics: analytics)
        let listener = AyahMenuListenerSpy()
        var eventsAtDismissal: [AnalyticsLibrarySpy.Event]?
        listener.onDismiss = { eventsAtDismissal = analytics.events }
        sut.listener = listener

        await sut.highlight(color: .green)

        XCTAssertEqual(eventsAtDismissal, [])
        XCTAssertTrue(listener.shownErrors.isEmpty)
    }

    func test_highlight_ignoresAnotherColorWhileWriting() async throws {
        let sut = makeSUT()
        let listener = AyahMenuListenerSpy()
        var laterTap: Task<Void, Never>?
        listener.onDismiss = { laterTap = laterTap ?? Task { await sut.highlight(color: .blue) } }
        sut.listener = listener

        await sut.highlight(color: .green)
        await laterTap?.value

        let stored = try await storedHighlights()
        XCTAssertEqual(stored, [verses[0]: .green, verses[1]: .green])
    }

    func test_highlight_ignoresRemoveWhileWriting() async throws {
        let sut = makeSUT()
        let listener = AyahMenuListenerSpy()
        var laterTap: Task<Void, Never>?
        listener.onDismiss = { laterTap = laterTap ?? Task { await sut.removeHighlight() } }
        sut.listener = listener

        await sut.highlight(color: .green)
        await laterTap?.value

        let stored = try await storedHighlights()
        XCTAssertEqual(stored, [verses[0]: .green, verses[1]: .green])
    }

    func test_highlight_inTheAlreadySelectedColor_onlyDismissesTheMenu() async throws {
        let highlighted = Date(timeIntervalSince1970: 1_700_000_000)
        for verse in verses {
            _ = try await database.quranDataService.setAyahHighlight(
                sura: verse.sura.suraNumber, ayah: verse.ayah, color: .green, timestamp: highlighted
            )
        }
        let analytics = AnalyticsLibrarySpy()
        let sut = makeSUT(highlightVerses: [verses[0]: .green, verses[1]: .green], analytics: analytics)
        let listener = AyahMenuListenerSpy()
        sut.listener = listener

        await sut.highlight(color: .green)

        XCTAssertTrue(listener.didDismiss)
        XCTAssertEqual(analytics.events, [])
        let stored = try await storedHighlightedAyahs()
        XCTAssertEqual(stored.map(\.lastUpdated), [highlighted, highlighted])
    }

    // MARK: - Remove

    func test_removeHighlight_clearsEverySelectedAyahAndKeepsOthers() async throws {
        let otherVerse = AyahNumber(quran: .hafsMadani1405, sura: 2, ayah: 2)!
        try await highlightService.setHighlight(.pink, for: verses + [otherVerse])
        let sut = makeSUT(highlightVerses: [verses[0]: .pink, verses[1]: .pink])

        await sut.removeHighlight()

        let stored = try await storedHighlights()
        XCTAssertEqual(stored, [otherVerse: .pink])
    }

    func test_removeHighlight_logsTheUnhighlightedVerseCount() async throws {
        try await highlightService.setHighlight(.pink, for: verses)
        let analytics = AnalyticsLibrarySpy()
        let sut = makeSUT(highlightVerses: [verses[0]: .pink, verses[1]: .pink], analytics: analytics)

        await sut.removeHighlight()

        XCTAssertEqual(analytics.events, [.init(name: "UnhighlightVersesNum", value: "2")])
    }

    func test_removeHighlight_dismissesTheMenuBeforeWriting() async throws {
        try await highlightService.setHighlight(.pink, for: verses)
        let analytics = AnalyticsLibrarySpy()
        let sut = makeSUT(highlightVerses: [verses[0]: .pink, verses[1]: .pink], analytics: analytics)
        let listener = AyahMenuListenerSpy()
        var eventsAtDismissal: [AnalyticsLibrarySpy.Event]?
        listener.onDismiss = { eventsAtDismissal = analytics.events }
        sut.listener = listener

        await sut.removeHighlight()

        XCTAssertEqual(eventsAtDismissal, [])
        XCTAssertTrue(listener.shownErrors.isEmpty)
    }

    func test_removeHighlight_ignoresAColorWhileWriting() async throws {
        try await highlightService.setHighlight(.pink, for: verses)
        let sut = makeSUT(highlightVerses: [verses[0]: .pink, verses[1]: .pink])
        let listener = AyahMenuListenerSpy()
        var laterTap: Task<Void, Never>?
        listener.onDismiss = { laterTap = laterTap ?? Task { await sut.highlight(color: .blue) } }
        sut.listener = listener

        await sut.removeHighlight()
        await laterTap?.value

        let stored = try await storedHighlights()
        XCTAssertEqual(stored, [:])
    }

    // MARK: - Selected Color

    func test_selectedHighlightColor_isTheColorOfASingleHighlightedAyah() {
        let sut = makeSUT(verses: [verses[0]], highlightVerses: [verses[0]: .yellow])

        XCTAssertEqual(sut.selectedHighlightColor, .yellow)
    }

    func test_selectedHighlightColor_isTheSharedColorWhenEverySelectedAyahHasIt() {
        let sut = makeSUT(highlightVerses: [verses[0]: .green, verses[1]: .green])

        XCTAssertEqual(sut.selectedHighlightColor, .green)
    }

    func test_selectedHighlightColor_isNilForDifferentColors() {
        let sut = makeSUT(highlightVerses: [verses[0]: .pink, verses[1]: .green])

        XCTAssertNil(sut.selectedHighlightColor)
    }

    func test_selectedHighlightColor_isNilWhenOnlySomeSelectedAyahsAreHighlighted() {
        let sut = makeSUT(highlightVerses: [verses[0]: .pink])

        XCTAssertNil(sut.selectedHighlightColor)
    }

    func test_selectedHighlightColor_isNilWhenNoSelectedAyahIsHighlighted() {
        let otherVerse = AyahNumber(quran: .hafsMadani1405, sura: 2, ayah: 2)!
        let sut = makeSUT(highlightVerses: [otherVerse: .pink])

        XCTAssertNil(sut.selectedHighlightColor)
    }

    // MARK: - Is Highlighted

    func test_isHighlighted_whenOnlySomeSelectedAyahsAreHighlighted() {
        let sut = makeSUT(highlightVerses: [verses[0]: .pink])

        XCTAssertTrue(sut.isHighlighted)
    }

    func test_isHighlighted_whenSelectedAyahsHaveDifferentColors() {
        let sut = makeSUT(highlightVerses: [verses[0]: .pink, verses[1]: .green])

        XCTAssertTrue(sut.isHighlighted)
    }

    func test_isHighlighted_isFalseWhenNoSelectedAyahIsHighlighted() {
        let otherVerse = AyahNumber(quran: .hafsMadani1405, sura: 2, ayah: 2)!
        let sut = makeSUT(highlightVerses: [otherVerse: .pink])

        XCTAssertFalse(sut.isHighlighted)
    }

    // MARK: Private

    private var verses: [AyahNumber] {
        [
            AyahNumber(quran: .hafsMadani1405, sura: 1, ayah: 7)!,
            AyahNumber(quran: .hafsMadani1405, sura: 2, ayah: 1)!,
        ]
    }

    private var highlightService: MobileSyncAyahHighlightService {
        MobileSyncAyahHighlightService(quranDataService: database.quranDataService)
    }

    private func makeSUT(
        verses: [AyahNumber]? = nil,
        highlightVerses: [AyahNumber: HighlightColor] = [:],
        analytics: AnalyticsLibrarySpy = AnalyticsLibrarySpy()
    ) -> AyahMenuViewModel {
        let unavailableDatabase = URL(fileURLWithPath: "/tmp/unavailable-quran-database")
        return AyahMenuViewModel(deps: .init(
            sourceView: UIView(),
            pointInView: .zero,
            verses: verses ?? self.verses,
            textRetriever: ShareableVerseTextRetriever(databasesURL: unavailableDatabase, quranFileURL: unavailableDatabase),
            notes: [],
            analytics: analytics,
            highlightService: highlightService,
            highlightVerses: highlightVerses,
            bookmarkedVerses: [],
            readingBookmark: nil,
            placedReadingBookmarks: []
        ))
    }

    private func storedHighlights() async throws -> [AyahNumber: HighlightColor] {
        var iterator = highlightService.highlightsSequence(quran: .hafsMadani1405).makeAsyncIterator()
        return try await iterator.next() ?? [:]
    }

    private func storedHighlightedAyahs() async throws -> [HighlightedAyah] {
        var iterator = highlightService.highlightedAyahsSequence(quran: .hafsMadani1405).makeAsyncIterator()
        return try await iterator.next() ?? []
    }
}
#endif
