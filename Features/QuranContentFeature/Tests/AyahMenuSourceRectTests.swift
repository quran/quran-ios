import AnalyticsFake
import AnnotationsService
import AppDependenciesFake
import MobileCoreTestSupport
import QuranImageFeature
import QuranKit
import QuranPagesFeature
import QuranTranslationFeature
import UIKit
import XCTest
@testable import QuranContentFeature

/// The area the ayah menu opens beside, on a 400×800 reader.
@MainActor
final class AyahMenuSourceRectTests: XCTestCase {
    override func setUp() async throws {
        try await super.setUp()
        try await MobileSyncTestDatabase.shared.reset()
        sut.menuSourceView = readerView
        sut.listener = listener
    }

    override func tearDown() async throws {
        try await MobileSyncTestDatabase.shared.reset()
        try await super.tearDown()
    }

    func test_draggingOverSeveralAyahs_surroundsThemAll() {
        showPages([[1: CGRect(x: 0, y: 100, width: 400, height: 50), 3: CGRect(x: 0, y: 200, width: 300, height: 50)]])

        sut.onViewLongPressStarted(at: verse(3))
        sut.onViewLongPressChanged(to: verse(1))
        sut.onViewLongPressEnded()

        XCTAssertEqual(listener.verses, [verse(1), verse(2), verse(3)])
        XCTAssertEqual(listener.rect, CGRect(x: 0, y: 100, width: 400, height: 150))
    }

    func test_ayahContinuingOnAPageOffScreen_usesThePartOnScreen() {
        showPages([
            [1: CGRect(x: 0, y: 700, width: 400, height: 50)],
            [1: CGRect(x: -400, y: 50, width: 400, height: 50)],
        ])

        sut.presentAyahMenu(for: verse(1))

        XCTAssertEqual(listener.rect, CGRect(x: 0, y: 700, width: 400, height: 50))
    }

    func test_selectionAcrossTwoPages_usesThePartOnTheSecondPage() {
        showPages([
            [1: CGRect(x: 200, y: 700, width: 200, height: 50)],
            [2: CGRect(x: 0, y: 50, width: 200, height: 50)],
        ])

        sut.onViewLongPressStarted(at: verse(1))
        sut.onViewLongPressChanged(to: verse(2))
        sut.onViewLongPressEnded()

        XCTAssertEqual(listener.rect, CGRect(x: 0, y: 50, width: 200, height: 50))
    }

    func test_ayahPartlyScrolledOff_usesTheVisiblePart() {
        showPages([[1: CGRect(x: 0, y: -300, width: 400, height: 400)]])

        sut.presentAyahMenu(for: verse(1))

        XCTAssertEqual(listener.rect, CGRect(x: 0, y: 0, width: 400, height: 100))
    }

    func test_ayahOffScreen_usesTheMiddleOfTheReader() {
        showPages([[:]])

        sut.presentAyahMenu(for: verse(1))

        XCTAssertEqual(listener.rect?.origin, CGPoint(x: 200, y: 400))
    }

    // MARK: Private

    private let readerView = UIView(frame: CGRect(x: 0, y: 0, width: 400, height: 800))
    private let listener = ContentListenerSpy()
    private lazy var sut: ContentViewModel = {
        let container = AppDependenciesFake()
        let overlayService = VerseOverlayService()
        return ContentViewModel(
            deps: .init(
                analytics: AnalyticsLibrarySpy(),
                lastPageUpdater: LastPageUpdater(service: container.lastPageService()),
                quran: .hafsMadani1405,
                overlayService: overlayService,
                imageDataSourceBuilder: ContentImageBuilder(container: container, overlayService: overlayService),
                translationDataSourceBuilder: ContentTranslationBuilder(container: container, overlayService: overlayService)
            ),
            input: QuranInput(initialPage: verse(1).page, lastPage: nil, navigationAyah: nil)
        )
    }()

    private func verse(_ ayah: Int) -> AyahNumber {
        AyahNumber(quran: .hafsMadani1405, sura: 2, ayah: ayah)!
    }

    /// Loads one page per element, each with the frames of its ayahs.
    private func showPages(_ pages: [[Int: CGRect]]) {
        sut.geometryActions = pages.enumerated().map { index, frames in
            PageGeometryActions(
                id: index,
                word: { _ in nil },
                verse: { _ in nil },
                frame: { ayahs in ayahs.compactMap { frames[$0.ayah] }.reduce(CGRect.null) { $0.union($1) } }
            )
        }
    }
}

@MainActor
private final class ContentListenerSpy: ContentListener {
    private(set) var rect: CGRect?
    private(set) var verses: [AyahNumber] = []

    func presentAyahMenu(in sourceView: UIView, at rect: CGRect, verses: [AyahNumber]) {
        self.rect = rect
        self.verses = verses
    }

    func userWillBeginDragScroll() {}
    func contentViewDidChangeVisiblePage() {}
    func presentReadingBookmarkMenu(for page: Page, in sourceView: UIView, at rect: CGRect) {}
    func focusReadingBookmark(at ayah: AyahNumber) {}
}
