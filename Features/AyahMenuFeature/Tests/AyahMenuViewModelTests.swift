#if QURAN_SYNC
import AnalyticsFake
import AnnotationsService
import Localization
import MobileSyncTestSupport
import NoorUI
import QuranAnnotations
import QuranAudioKit
import QuranKit
import QuranResources
import QuranTextKit
import ReadingBookmarkMenuFeature
import UIKit
import XCTest
@testable import AyahMenuFeature

@MainActor
final class AyahMenuViewModelTests: XCTestCase {
    func test_bookmark_requestsEditorForCrossSuraSelection() {
        let sut = makeSUT()
        let listener = AyahMenuListenerSpy()
        sut.listener = listener

        sut.bookmark()

        XCTAssertEqual(listener.bookmarkedVerses, verses)
    }

    func test_isInCollection_isFalseWhenNoSelectedAyahBelongsToACollection() {
        let sut = makeSUT(highlightVerses: [verses[0]: .green, verses[1]: .green])

        XCTAssertFalse(sut.isInCollection)
    }

    func test_isInCollection_isTrueWhenAnySelectedAyahBelongsToACollection() {
        let sut = makeSUT(bookmarkedVerses: [verses[0]])

        XCTAssertTrue(sut.isInCollection)
    }

    func test_isInCollection_isFalseWhenOnlyUnselectedAyahsBelongToACollection() {
        let otherVerse = AyahNumber(quran: .hafsMadani1405, sura: 2, ayah: 2)!
        let sut = makeSUT(bookmarkedVerses: [otherVerse])

        XCTAssertFalse(sut.isInCollection)
    }

    func test_notesTitle_showsLocalizedNumberOfNotes() {
        let sut = makeSUT(notes: [
            note(id: "first"),
            note(id: "second"),
        ])

        XCTAssertEqual(sut.notesTitle, lFormat("ayah.menu.notes-count", 2))
        XCTAssertEqual(lFormat("ayah.menu.notes-count", language: .english, 2), "Notes (2)")
        XCTAssertEqual(lFormat("ayah.menu.notes-count", language: .arabic, 2), "الملاحظات (2)")
    }

    func test_editNote_requestsNotesListAndNewNoteWhenSelectionHasNoNotes() async {
        let sut = makeSUT()
        let listener = AyahMenuListenerSpy()
        sut.listener = listener

        await sut.editNote()

        XCTAssertEqual(listener.shownNoteVerses, verses)
        XCTAssertTrue(listener.isAddingNewNote)
    }

    func test_editNote_requestsOnlyNotesListWhenSelectionHasNotes() async {
        let sut = makeSUT(notes: [note(id: "note")])
        let listener = AyahMenuListenerSpy()
        sut.listener = listener

        await sut.editNote()

        XCTAssertEqual(listener.shownNoteVerses, verses)
        XCTAssertFalse(listener.isAddingNewNote)
    }

    func test_playSubtitle_followsSavedQuarterAndHizb() {
        let originalAudioEnd = AudioPreferences.shared.audioEnd
        defer { AudioPreferences.shared.audioEnd = originalAudioEnd }
        let sut = makeSUT(verses: [verses[0]])

        AudioPreferences.shared.audioEnd = .quarter
        XCTAssertEqual(sut.playSubtitle, l("ayah.menu.play-end-quarter"))

        AudioPreferences.shared.audioEnd = .hizb
        XCTAssertEqual(sut.playSubtitle, l("ayah.menu.play-end-hizb"))
    }

    func test_share_sharesSelectedVerseText() async throws {
        let originalQuranMode = QuranContentStatePreferences.shared.quranMode
        defer { QuranContentStatePreferences.shared.quranMode = originalQuranMode }
        QuranContentStatePreferences.shared.quranMode = .arabic
        let sut = makeSUT(verses: [AyahNumber(quran: .hafsMadani1405, sura: 1, ayah: 1)!], textRetriever: availableTextRetriever)
        let listener = AyahMenuListenerSpy()
        sut.listener = listener

        await sut.share()

        let sharedText = try XCTUnwrap(listener.sharedLines?.first)
        XCTAssertEqual(listener.sharedLines?.count, 1)
        XCTAssertTrue(sharedText.contains("﴿ ١ ﴾"))
        XCTAssertTrue(sharedText.hasSuffix("\n\nAl-Fātihah 1:1"))
        XCTAssertTrue(listener.shownErrors.isEmpty)
    }

    func test_share_showsErrorWhenVerseTextIsUnavailable() async {
        let sut = makeSUT()
        let listener = AyahMenuListenerSpy()
        sut.listener = listener

        await sut.share()

        XCTAssertEqual(listener.shownErrors.count, 1)
        XCTAssertNil(listener.sharedLines)
    }

    func test_copy_logsCopiedVerseCount() async {
        useArabicQuranMode()
        let analytics = AnalyticsLibrarySpy()
        let sut = makeSUT(textRetriever: availableTextRetriever, analytics: analytics)
        sut.listener = AyahMenuListenerSpy()

        await sut.copy()

        XCTAssertEqual(analytics.events, [.init(name: "AyahMenuCopyVersesNum", value: "2")])
    }

    func test_share_logsSharedVerseCount() async {
        useArabicQuranMode()
        let analytics = AnalyticsLibrarySpy()
        let sut = makeSUT(textRetriever: availableTextRetriever, analytics: analytics)
        sut.listener = AyahMenuListenerSpy()

        await sut.share()

        XCTAssertEqual(analytics.events, [.init(name: "AyahMenuShareVersesNum", value: "2")])
    }

    func test_share_logsNothingWhenVerseTextIsUnavailable() async {
        let analytics = AnalyticsLibrarySpy()
        let sut = makeSUT(analytics: analytics)
        sut.listener = AyahMenuListenerSpy()

        await sut.share()

        XCTAssertEqual(analytics.events, [])
    }

    func test_copy_showsErrorWhenVerseTextIsUnavailable() async {
        let sut = makeSUT()
        let listener = AyahMenuListenerSpy()
        sut.listener = listener

        await sut.copy()

        XCTAssertEqual(listener.shownErrors.count, 1)
        // `showError` dismisses the menu itself; dismissing it first would leave that dismissal in flight.
        XCTAssertFalse(listener.didDismiss)
    }

    private var verses: [AyahNumber] {
        [
            AyahNumber(quran: .hafsMadani1405, sura: 1, ayah: 7)!,
            AyahNumber(quran: .hafsMadani1405, sura: 2, ayah: 1)!,
        ]
    }

    /// Shares only the Arabic text, so the test needs no translation databases.
    private func useArabicQuranMode() {
        let originalQuranMode = QuranContentStatePreferences.shared.quranMode
        QuranContentStatePreferences.shared.quranMode = .arabic
        addTeardownBlock { @MainActor in
            QuranContentStatePreferences.shared.quranMode = originalQuranMode
        }
    }

    private func makeSUT(
        verses: [AyahNumber]? = nil,
        notes: [Note] = [],
        highlightVerses: [AyahNumber: HighlightColor] = [:],
        bookmarkedVerses: Set<AyahNumber> = [],
        textRetriever: ShareableVerseTextRetriever? = nil,
        analytics: AnalyticsLibrarySpy = AnalyticsLibrarySpy()
    ) -> AyahMenuViewModel {
        AyahMenuViewModel(deps: .init(
            sourceView: UIView(),
            pointInView: .zero,
            verses: verses ?? self.verses,
            textRetriever: textRetriever ?? unavailableTextRetriever,
            notes: notes,
            analytics: analytics,
            highlightService: MobileSyncAyahHighlightService(quranDataService: MobileSyncTestDatabase.shared.quranDataService),
            highlightVerses: highlightVerses,
            bookmarkedVerses: bookmarkedVerses,
            readingBookmarks: [],
            readingBookmarkActions: ReadingBookmarkActions(
                service: MobileSyncReadingBookmarkService(quranDataService: MobileSyncTestDatabase.shared.quranDataService),
                likely: LikelyReadingBookmark()
            ),
            showToast: { _ in }
        ))
    }

    private var unavailableTextRetriever: ShareableVerseTextRetriever {
        ShareableVerseTextRetriever(databasesURL: unavailableDatabase, quranFileURL: unavailableDatabase)
    }

    private var availableTextRetriever: ShareableVerseTextRetriever {
        ShareableVerseTextRetriever(
            databasesURL: unavailableDatabase,
            quranFileURL: QuranResources.quranUthmaniV2Database
        )
    }

    private var unavailableDatabase: URL {
        URL(fileURLWithPath: "/tmp/unavailable-quran-database")
    }

    private func note(id: String) -> Note {
        Note(
            id: id,
            text: "Note",
            verses: [verses[0]],
            modifiedDate: .distantPast
        )
    }
}
#endif
