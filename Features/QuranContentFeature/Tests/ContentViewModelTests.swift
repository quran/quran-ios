import AnalyticsFake
import AnnotationsService
import AppDependenciesFake
import CombineSchedulers
import MobileCoreTestSupport
import NoorUI
import QuranAnnotations
import QuranImageFeature
import QuranKit
import QuranText
import QuranTextKit
import UIKit
import XCTest
@testable import QuranContentFeature
@testable import QuranTranslationFeature

@MainActor
final class ContentViewModelTests: XCTestCase {
    override func setUp() async throws {
        try await super.setUp()
        try await MobileSyncTestDatabase.shared.reset()
        previousQuranMode = QuranContentStatePreferences.shared.quranMode
        previousDimsOtherAyahs = QuranContentStatePreferences.shared.dimsOtherAyahs
        QuranContentStatePreferences.shared.quranMode = .arabic
    }

    override func tearDown() async throws {
        QuranContentStatePreferences.shared.quranMode = previousQuranMode
        QuranContentStatePreferences.shared.dimsOtherAyahs = previousDimsOtherAyahs
        try await MobileSyncTestDatabase.shared.reset()
        try await super.tearDown()
    }

    func testDismissingTheAyahMenuClearsTheSelectionAfterNavigating() {
        let sut = makeSUT()
        sut.onPageContentAppear(pagingStrategy: .singlePage)

        sut.onViewLongPressStarted(at: .zero, sourceView: UIView(), verse: verse(5))
        scheduler.advance()

        XCTAssertEqual(service.overlays.selectedVerses, [verse(5)])
        XCTAssertNil(service.overlays.navigationHighlight)

        sut.removeAyahMenuHighlight()
        scheduler.advance()

        XCTAssertEqual(service.overlays.selectedVerses, [])
        XCTAssertEqual(sut.overlays, service.overlays)
    }

    func testPressingAnAyahThatStartsOnThePageBeforeKeepsThePage() {
        let sut = makeSUT(initialPage: page(4))
        let pressed = page(3).verses[0]

        sut.onViewLongPressStarted(at: .zero, sourceView: UIView(), verse: pressed)
        scheduler.advance()

        XCTAssertEqual(service.overlays.selectedVerses, [pressed])
        XCTAssertEqual(sut.visiblePages, [page(4)])

        // Moving to another ayah in the menu shows its page.
        sut.highlightTranslationVerse(page(3).verses[1])
        scheduler.advance()

        XCTAssertEqual(sut.visiblePages, [page(3)])
    }

    func testPlaybackOnAnotherPageCanStopAfterNavigating() {
        let playing = Quran.hafsMadani1405.pages[2].firstVerse
        let sut = makeSUT()

        sut.highlightReadingAyah(playing)
        scheduler.advance()

        XCTAssertEqual(sut.visiblePages, [playing.page])
        XCTAssertEqual(service.overlays.playingVerses, [playing])
        XCTAssertNil(service.overlays.navigationTarget)
        XCTAssertNil(service.overlays.navigationHighlight)

        sut.highlightReadingAyah(nil)
        scheduler.advance()

        XCTAssertEqual(service.overlays.playingVerses, [])
        XCTAssertEqual(sut.overlays, service.overlays)
    }

    func testHighlightFadesAfterContentScrollsToTheTarget() {
        let sut = makeSUT()

        service.consumeNavigationTarget(verse(1))
        scheduler.advance(by: .milliseconds(1500))

        XCTAssertNil(service.overlays.navigationHighlight)
        withExtendedLifetime(sut) { }
    }

    func testDragHidesTheNavigation() {
        let sut = makeSUT()

        sut.onUserWillBeginDragScroll()

        XCTAssertNil(service.overlays.navigationTarget)
        XCTAssertNil(service.overlays.navigationHighlight)
    }

    func testPageChangeClearsTheNavigation() {
        let sut = makeSUT()

        sut.visiblePages = [Quran.hafsMadani1405.pages[2]]

        XCTAssertNil(service.overlays.navigationTarget)
        XCTAssertNil(service.overlays.navigationHighlight)
    }

    func testFollowingAVerseReferenceMovesToItsPageAndHighlightsIt() {
        let sut = makeSUT()
        let reference = AyahNumber(quran: .hafsMadani1405, sura: 6, ayah: 38)!

        sut.followVerseReference(from: verse(1), to: reference)

        XCTAssertEqual(sut.visiblePages, [reference.page])
        XCTAssertEqual(service.overlays.navigationTarget, reference)
        XCTAssertEqual(service.overlays.navigationHighlight, reference)
    }

    func testFollowingAVerseReferenceOnTheVisiblePageScrollsWithoutTurningIt() {
        let sut = makeSUT()
        let reference = verse(5)
        XCTAssertEqual(reference.page, verse(1).page)

        sut.followVerseReference(from: verse(1), to: reference)

        XCTAssertEqual(sut.visiblePages, [verse(1).page])
        XCTAssertEqual(service.overlays.navigationTarget, reference)
    }

    func testGoingBackFromAVerseReferenceReturnsToTheFootnotesVerse() throws {
        let sut = makeSUT()
        sut.followVerseReference(from: verse(1), to: AyahNumber(quran: .hafsMadani1405, sura: 6, ayah: 38)!)

        try XCTUnwrap(sut.toast?.action).handler()

        XCTAssertEqual(sut.visiblePages, [verse(1).page])
        XCTAssertEqual(service.overlays.navigationTarget, verse(1))
        XCTAssertEqual(service.overlays.navigationHighlight, verse(1))
    }

    func testModeChangeScrollsRebuiltContentToTheNavigatedVerse() {
        let sut = makeSUT()
        sut.onPageContentAppear(pagingStrategy: .singlePage)
        service.consumeNavigationTarget(verse(1))

        QuranContentStatePreferences.shared.quranMode = .translation
        sut.onPageContentAppear(pagingStrategy: .singlePage)

        XCTAssertEqual(service.overlays.navigationTarget, verse(1))
    }

    func testPaginationChangeScrollsRebuiltContentToTheNavigatedVerse() {
        let sut = makeSUT()
        sut.onPageContentAppear(pagingStrategy: .singlePage)
        service.consumeNavigationTarget(verse(1))

        sut.onPageContentAppear(pagingStrategy: .singlePage)

        XCTAssertNil(service.overlays.navigationTarget)

        sut.onPageContentAppear(pagingStrategy: .doublePage)

        XCTAssertEqual(service.overlays.navigationTarget, verse(1))
    }

    func testDragStopsRebuiltContentFromScrollingBack() {
        let sut = makeSUT()
        sut.onPageContentAppear(pagingStrategy: .singlePage)
        service.consumeNavigationTarget(verse(1))

        sut.onUserWillBeginDragScroll()
        QuranContentStatePreferences.shared.quranMode = .translation
        sut.onPageContentAppear(pagingStrategy: .singlePage)

        XCTAssertNil(service.overlays.navigationTarget)
    }

    func testPlaybackStopsRebuiltContentFromScrollingBack() {
        let sut = makeSUT()
        sut.onPageContentAppear(pagingStrategy: .singlePage)

        sut.highlightReadingAyah(verse(3))
        scheduler.advance()
        QuranContentStatePreferences.shared.quranMode = .translation
        sut.onPageContentAppear(pagingStrategy: .singlePage)
        sut.highlightReadingAyah(nil)
        scheduler.advance()

        XCTAssertNil(service.overlays.navigationTarget)
        XCTAssertNil(service.overlays.firstScrollingVerse())
    }

    func testModeChangeScrollsTheIncomingContentNotTheOutgoingContent() async {
        let sut = makeSUT()
        sut.onPageContentAppear(pagingStrategy: .singlePage)
        let outgoing = makeTranslationContent()
        outgoing.onAppear()
        await drainMainQueue()
        XCTAssertNil(service.overlays.navigationTarget)
        var outgoingScrolls: [AyahNumber?] = []
        let outgoingSubscription = outgoing.$scrollToItem.dropFirst().sink { outgoingScrolls.append($0?.ayah) }
        defer { outgoingSubscription.cancel() }

        // SwiftUI may show the incoming pages before it removes the outgoing ones.
        QuranContentStatePreferences.shared.quranMode = .translation
        sut.onPageContentAppear(pagingStrategy: .singlePage)
        outgoing.onDisappear()
        let incoming = makeTranslationContent()
        incoming.onAppear()
        await drainMainQueue()

        XCTAssertEqual(outgoingScrolls, [])
        XCTAssertEqual(incoming.scrollToItem?.ayah, verse(1))
        XCTAssertNil(service.overlays.navigationTarget)
    }

    // MARK: Visible Pages

    func testDoublePagesShowTheOpeningPageSpread() {
        let sut = makeSUT(initialPage: page(1))

        sut.onPagingStrategyChange(.doublePage)

        XCTAssertEqual(sut.visiblePages, [page(1), page(2)])
    }

    func testDoublePagesRoundTripKeepsTheOpeningPage() {
        let sut = makeSUT(initialPage: page(4))
        sut.onPagingStrategyChange(.singlePage)

        sut.onPagingStrategyChange(.doublePage)
        sut.onPagingStrategyChange(.singlePage)

        XCTAssertEqual(sut.visiblePages, [page(4)])
    }

    func testDoublePagesRoundTripKeepsTheNavigatedVerse() {
        let navigated = page(4).firstVerse
        let sut = makeSUT(initialPage: page(4), navigationAyah: navigated)
        sut.onPagingStrategyChange(.singlePage)

        sut.onPagingStrategyChange(.doublePage)
        sut.onPagingStrategyChange(.singlePage)

        XCTAssertEqual(sut.visiblePages, [page(4)])
        XCTAssertEqual(service.overlays.navigationHighlight, navigated)
    }

    func testSinglePagesAfterSwipingToASpreadShowItsFirstPage() {
        let sut = makeSUT(initialPage: page(1))
        sut.onPagingStrategyChange(.doublePage)
        sut.visiblePages = [page(3), page(4)]

        sut.onPagingStrategyChange(.singlePage)

        XCTAssertEqual(sut.visiblePages, [page(3)])
    }

    func testPlaybackOnDoublePagesShowsThePlayingVerseSpreadThenItsPage() {
        let playing = page(6).firstVerse
        let sut = makeSUT(initialPage: page(1))
        sut.onPagingStrategyChange(.doublePage)

        sut.highlightReadingAyah(playing)
        scheduler.advance()

        XCTAssertEqual(sut.visiblePages, [page(5), page(6)])

        sut.onPagingStrategyChange(.singlePage)

        XCTAssertEqual(sut.visiblePages, [page(6)])
    }

    func testVerseReferenceOnDoublePagesShowsTheReferencedSpreadThenItsPage() {
        let reference = page(6).firstVerse
        let sut = makeSUT(initialPage: page(1))
        sut.onPagingStrategyChange(.doublePage)

        sut.followVerseReference(from: page(1).firstVerse, to: reference)

        XCTAssertEqual(sut.visiblePages, [page(5), page(6)])

        sut.onPagingStrategyChange(.singlePage)

        XCTAssertEqual(sut.visiblePages, [page(6)])
        XCTAssertEqual(service.overlays.navigationHighlight, reference)
    }

    func testVerseReferenceWithinTheSpreadKeepsItsPageOnSinglePages() {
        let reference = page(6).firstVerse
        let sut = makeSUT(initialPage: page(5))
        sut.onPagingStrategyChange(.doublePage)

        sut.followVerseReference(from: page(5).firstVerse, to: reference)
        sut.onPagingStrategyChange(.singlePage)

        XCTAssertEqual(sut.visiblePages, [page(6)])
        XCTAssertEqual(service.overlays.navigationHighlight, reference)
    }

    // MARK: Dim Other Ayahs

    func testOverlaysStartWithTheDimOtherAyahsPreference() {
        QuranContentStatePreferences.shared.dimsOtherAyahs = true

        let sut = makeSUT()

        XCTAssertTrue(service.overlays.dimsOtherAyahs)
        withExtendedLifetime(sut) { }
    }

    func testOverlaysFollowLaterDimOtherAyahsPreferenceChanges() {
        QuranContentStatePreferences.shared.dimsOtherAyahs = false
        let sut = makeSUT()

        QuranContentStatePreferences.shared.dimsOtherAyahs = true

        XCTAssertTrue(service.overlays.dimsOtherAyahs)
        withExtendedLifetime(sut) { }
    }

    // MARK: Private

    private let service = VerseOverlayService()
    private let scheduler = DispatchQueue.test
    private let container = AppDependenciesFake()
    private var previousQuranMode = QuranMode.arabic
    private var previousDimsOtherAyahs = false

    private func verse(_ ayah: Int) -> AyahNumber {
        AyahNumber(quran: .hafsMadani1405, sura: 2, ayah: ayah)!
    }

    /// Translation content for the navigated page, already loaded.
    private func makeTranslationContent() -> ContentTranslationViewModel {
        let unavailableURL = URL(fileURLWithPath: "/tmp/unavailable-quran-content-test")
        let viewModel = ContentTranslationViewModel(
            localTranslationsRetriever: .init(databasesURL: unavailableURL),
            dataService: .init(databasesURL: unavailableURL, quranFileURL: unavailableURL),
            overlayService: service
        )
        let verses = verse(1).page.verses
        viewModel.verses = verses
        viewModel.commitLoadedContent(
            verses: verses,
            translations: [],
            verseTexts: Dictionary(uniqueKeysWithValues: verses.map { verse in
                (verse, VerseText(arabicText: "Arabic", translations: [], arabicPrefix: [], arabicSuffix: []))
            })
        )
        return viewModel
    }

    /// Runs the content view models' scrolls, which they defer to the next main-queue turn.
    private func drainMainQueue() async {
        await withCheckedContinuation { continuation in
            DispatchQueue.main.async { continuation.resume() }
        }
    }

    private func page(_ number: Int) -> Page {
        Page(quran: .hafsMadani1405, pageNumber: number)!
    }

    /// Opens navigated to `verse(1)`, or at `initialPage` navigated to `navigationAyah`.
    private func makeSUT(initialPage: Page? = nil, navigationAyah: AyahNumber? = nil) -> ContentViewModel {
        let deps = ContentViewModel.Deps(
            analytics: AnalyticsLibrarySpy(),
            lastPageUpdater: LastPageUpdater(service: container.lastPageService()),
            quran: .hafsMadani1405,
            overlayService: service,
            imageDataSourceBuilder: ContentImageBuilder(container: container, overlayService: service),
            translationDataSourceBuilder: ContentTranslationBuilder(container: container, overlayService: service)
        )
        let input = initialPage.map { QuranInput(initialPage: $0, lastPage: nil, navigationAyah: navigationAyah) }
            ?? QuranInput(initialPage: verse(1).page, lastPage: nil, navigationAyah: verse(1))
        return ContentViewModel(deps: deps, input: input, scheduler: scheduler.eraseToAnyScheduler())
    }
}
