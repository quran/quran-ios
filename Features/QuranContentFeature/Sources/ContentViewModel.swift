//
//  ContentViewModel.swift
//  Quran
//
//  Created by Afifi, Mohamed on 9/1/19.
//  Copyright © 2019 Quran.com. All rights reserved.
//

import Analytics
import AnnotationsService
import Combine
import CombineSchedulers
import Crashing
import NoorUI
import QuranAnnotations
import QuranImageFeature
import QuranKit
import QuranPagesFeature
import QuranText
import QuranTextKit
import QuranTranslationFeature
import TranslationService
import UIKit
import Utilities
import VLogging

@MainActor
public protocol ContentListener: AnyObject {
    func userWillBeginDragScroll()
    func contentViewDidChangeVisiblePage()
    /// `rect` is the visible area of the verses in `sourceView`.
    func presentAyahMenu(in sourceView: UIView, at rect: CGRect, verses: [AyahNumber])
    func presentReadingBookmarkMenu(for page: Page, in sourceView: UIView, at rect: CGRect)
    /// `bookmark` is as its ribbon on `page` drew it.
    func clearReadingBookmark(_ bookmark: PlacedReadingBookmark, on page: Page)
    /// An ayah's number or reading bookmark underline was tapped; its reading becomes the one the reader offers first.
    func focusReadingBookmark(at ayah: AyahNumber)
}

@MainActor
public final class ContentViewModel: ObservableObject {
    struct Deps {
        let analytics: AnalyticsLibrary
        let quranContentStatePreferences = QuranContentStatePreferences.shared
        let fontSizePreferences = FontSizePreferences.shared
        let selectedTranslationsPreferences = SelectedTranslationsPreferences.shared
        let lastPageUpdater: LastPageUpdater
        let quran: Quran

        let overlayService: VerseOverlayService

        let imageDataSourceBuilder: ContentImageBuilder
        let translationDataSourceBuilder: ContentTranslationBuilder
    }

    private struct ContentLayout: Equatable {
        let quranMode: QuranMode
        let pagingStrategy: PagingStrategy
    }

    private struct LongPressData {
        var startVerse: AyahNumber
        var endVerse: AyahNumber
        /// Whether the press selected the verses, rather than the menu afterwards.
        var isSelectedByPress = true
    }

    // MARK: Lifecycle

    init(
        deps: Deps,
        input: QuranInput,
        scheduler: AnySchedulerOf<DispatchQueue> = .main,
        notificationCenter: NotificationCenter = .default
    ) {
        self.deps = deps
        self.input = input

        anchorPage = input.initialPage
        visiblePages = [input.initialPage]
        pagesOnScreen = [input.initialPage]

        let overlayService = deps.overlayService
        navigationHighlighter = NavigationHighlighter(overlayService: overlayService, scheduler: scheduler)
        _overlays = PublishedBinding(
            wrappedValue: overlayService.overlays,
            updates: overlayService.$overlays,
            set: { overlayService.overlays = $0 }
        )

        let contentStatePreferences = deps.quranContentStatePreferences
        _twoPagesEnabled = PublishedBinding(
            wrappedValue: contentStatePreferences.twoPagesEnabled,
            updates: contentStatePreferences.$twoPagesEnabled,
            set: { contentStatePreferences.twoPagesEnabled = $0 }
        )
        _quranMode = PublishedBinding(
            wrappedValue: contentStatePreferences.quranMode,
            updates: contentStatePreferences.$quranMode,
            set: { contentStatePreferences.quranMode = $0 }
        )

        overlays.dimsOtherAyahs = contentStatePreferences.dimsOtherAyahs
        contentStatePreferences.$dimsOtherAyahs
            .sink { [weak self] in self?.overlays.dimsOtherAyahs = $0 }
            .store(in: &cancellables)

        $overlays
            .zip($overlays.dropFirst())
            // `VerseOverlayService` publishes before storing; a page change that writes overlays
            // within that emission would be overwritten, so react once the change is stored.
            .receive(on: scheduler)
            .sink { [weak self] oldValue, newValue in
                guard let self, let ayah = newValue.verseToScrollTo(comparingTo: oldValue) else {
                    return
                }
                // An ayah can start on the page before the one it was pressed on, as IndoPak's 6:73 does.
                let pressChangedSelection = newValue.selectedVerses != oldValue.selectedVerses
                    && longPressData?.isSelectedByPress == true
                if !pressChangedSelection || visiblePages.contains(ayah.page) {
                    showPages(anchoredAt: ayah.page)
                }
            }
            .store(in: &cancellables)
        $quranMode
            .dropFirst()
            .sink { [weak self] _ in self?.updateQuranModeCrashContext() }
            .store(in: &cancellables)

        notificationCenter.publisher(for: UIApplication.didEnterBackgroundNotification)
            .sink { [weak self] _ in self?.isInBackground = true }
            .store(in: &cancellables)
        notificationCenter.publisher(for: UIApplication.willEnterForegroundNotification)
            .sink { [weak self] _ in self?.isInBackground = false }
            .store(in: &cancellables)

        updateQuranModeCrashContext()

        configureInitialPage()
    }

    // MARK: Public

    /// Follows `visiblePages`, except in the background, where iOS denies the GPU a new page needs.
    @Published public private(set) var pagesOnScreen: [Page]

    @Published public var visiblePages: [Page] {
        didSet {
            // A swipe moves off the anchor; re-anchor at the first visible page.
            if !visiblePages.contains(anchorPage), let firstPage = visiblePages.first {
                anchorPage = firstPage
            }
            visiblePagesUpdated()
            updatePagesOnScreen()
        }
    }

    public func removeAyahMenuHighlight() {
        longPressData = nil
    }

    public func highlightTranslationVerse(_ verse: AyahNumber) {
        longPressData?.isSelectedByPress = false
        longPressData?.startVerse = verse
        longPressData?.endVerse = verse
    }

    public func highlightWord(_ word: Word?) {
        overlays.pointedWord = word
    }

    public func highlightReadingAyah(_ ayah: AyahNumber?) {
        if ayah != nil {
            // Playback takes over scrolling; don't pull the reader back to the navigated verse when it stops.
            navigationHighlighter.hide()
        }
        overlays.playingVerses = [ayah].compactMap { $0 }
    }

    /// Selects `ayah` and asks the listener to open its menu, as a press on it does.
    public func presentAyahMenu(for ayah: AyahNumber) {
        onViewLongPressStarted(at: ayah)
        onViewLongPressEnded()
    }

    // MARK: Internal

    let deps: Deps
    weak var listener: ContentListener?

    @PublishedBinding var quranMode: QuranMode

    @PublishedBinding var twoPagesEnabled: Bool?
    @Published var geometryActions: [PageGeometryActions] = []
    weak var menuSourceView: UIView?

    @PublishedBinding var overlays: VerseOverlays

    func pagingStrategy(windowSize: CGSize, isRegularHeight: Bool) -> PagingStrategy {
        let isEnabled = TwoPagesUtils.isEnabled(preference: twoPagesEnabled, windowSize: windowSize, isRegularHeight: isRegularHeight)
        return isEnabled ? .doublePage : .singlePage
    }

    func onViewLongPressStarted(at verse: AyahNumber) {
        navigationHighlighter.hide()
        longPressData = LongPressData(startVerse: verse, endVerse: verse)
    }

    func onViewLongPressChanged(to verse: AyahNumber) {
        guard var longPressData else {
            return
        }
        longPressData.endVerse = verse
        self.longPressData = longPressData
    }

    func onViewLongPressEnded() {
        guard let menuSourceView, let selectedVerses else {
            return
        }
        listener?.presentAyahMenu(
            in: menuSourceView,
            at: visibleArea(of: selectedVerses, in: menuSourceView),
            verses: selectedVerses
        )
    }

    func onViewLongPressCancelled() {
        longPressData = nil
    }

    func onUserWillBeginDragScroll() {
        navigationHighlighter.hide()
        listener?.userWillBeginDragScroll()
    }

    /// Scrolls content rebuilt for another mode or pagination to the navigated verse again.
    func onPageContentAppear(pagingStrategy: PagingStrategy) {
        let layout = ContentLayout(quranMode: quranMode, pagingStrategy: pagingStrategy)
        defer { contentLayout = layout }
        if let contentLayout, contentLayout != layout {
            navigationHighlighter.rearm()
        }
    }

    /// Pagination writes the visible pages only on swipes, so without this the opening page, or the
    /// pages shown before rotating, would stay the visible pages.
    func onPagingStrategyChange(_ pagingStrategy: PagingStrategy) {
        self.pagingStrategy = pagingStrategy
        showPages(anchoredAt: anchorPage)
    }

    func onVisiblePageChanged() {
        listener?.contentViewDidChangeVisiblePage()
    }

    func onAyahNumberTapped(_ ayah: AyahNumber) {
        listener?.focusReadingBookmark(at: ayah)
        presentAyahMenu(for: ayah)
    }

    func onPageReadingBookmarkAction(_ action: PageReadingBookmarkRibbonsAction, on page: Page) {
        switch action {
        case .clear(let bookmark):
            listener?.clearReadingBookmark(bookmark, on: page)
        case .showAll(let globalFrame):
            guard let sourceView = menuSourceView else {
                return
            }
            let rect = sourceView.convert(globalFrame, from: nil)
            listener?.presentReadingBookmarkMenu(for: page, in: sourceView, at: rect)
        }
    }

    // MARK: Private

    private var cancellables: Set<AnyCancellable> = []

    private let input: QuranInput
    private let navigationHighlighter: NavigationHighlighter
    /// The layout pages last appeared in; nil until they first appear.
    private var contentLayout: ContentLayout?
    private var pagingStrategy = PagingStrategy.singlePage
    /// The page the reader is on, always one of the visible pages. Single pages show it after a spread.
    private var anchorPage: Page

    private var isInBackground = false {
        didSet { updatePagesOnScreen() }
    }

    private var longPressData: LongPressData? {
        didSet {
            overlays.selectedVerses = selectedVerses ?? []
        }
    }

    private var selectedVerses: [AyahNumber]? {
        guard let longPressData else {
            return nil
        }
        var start = longPressData.startVerse
        var end = longPressData.endVerse
        if end < start {
            swap(&start, &end)
        }
        return start.array(to: end)
    }

    private func visibleArea(of verses: [AyahNumber], in view: UIView) -> CGRect {
        let areas = geometryActions
            .map { $0.frame(verses) }
            .filter { !$0.isNull }
            // Pages beside the visible ones are loaded too, outside the bounds.
            .map { view.convert($0, from: nil).intersection(view.bounds) }
            .filter { !$0.isEmpty }
        // Of two pages, the leftmost is the second, where the verses end.
        return areas.min { $0.minX < $1.minX } ?? CGRect(x: view.bounds.midX, y: view.bounds.midY, width: 1, height: 1)
    }

    private func showPages(anchoredAt page: Page) {
        anchorPage = page
        let pages = pagingStrategy.visiblePages(containing: page, in: deps.quran.pages)
        if pages != visiblePages {
            visiblePages = pages
        }
    }

    private func updatePagesOnScreen() {
        if !isInBackground, pagesOnScreen != visiblePages {
            pagesOnScreen = visiblePages
        }
    }

    private func configureInitialPage() {
        deps.lastPageUpdater.configure(initialPage: input.initialPage, lastPage: input.lastPage)
        navigationHighlighter.navigate(to: input.navigationAyah)
    }

    private func visiblePagesUpdated() {
        // Forget the navigation when the reader leaves its page.
        navigationHighlighter.visiblePagesChanged(to: visiblePages)

        let pages = visiblePages
        let isTranslationView = deps.quranContentStatePreferences.quranMode == .translation
        updateQuranModeCrashContext()
        crashContext.setVisiblePages(pages.map(\.pageNumber))
        deps.analytics.showing(
            pages: pages,
            isTranslation: isTranslationView,
            numberOfSelectedTranslations: deps.selectedTranslationsPreferences.selectedTranslationIds.count,
            arabicFontSize: deps.fontSizePreferences.arabicFontSize,
            translationFontSize: deps.fontSizePreferences.translationFontSize
        )
        if isTranslationView {
            logger.info("Using translations \(deps.selectedTranslationsPreferences.selectedTranslationIds)")
        }

        updateLastPageTo(pages)
    }

    private func updateQuranModeCrashContext() {
        let mode = quranMode == .translation ? "translation" : "arabic"
        crashContext.setQuranMode(
            mode,
            selectedTranslationCount: deps.selectedTranslationsPreferences.selectedTranslationIds.count
        )
        if quranMode == .translation {
            crashContext.setActiveList(
                owner: "quran_translation",
                mode: "translations",
                generation: 0,
                sectionCount: visiblePages.count,
                rowCount: 0
            )
        } else {
            crashContext.clearActiveList(owner: "quran_translation")
        }
    }

    private func updateLastPageTo(_ pages: [Page]) {
        deps.lastPageUpdater.updateTo(pages: pages)
    }
}

private extension AnalyticsLibrary {
    func showing(
        pages: [Page],
        isTranslation: Bool,
        numberOfSelectedTranslations: Int,
        arabicFontSize: FontSize,
        translationFontSize: FontSize
    ) {
        logEvent("PageNumbers", value: pages.description)
        logEvent("PageIsTranslation", value: isTranslation.description)
        logEvent("PageViewingMode", value: isTranslation ? "Translation" : "Arabic")
        if isTranslation {
            logEvent("PageTranslationsNum", value: numberOfSelectedTranslations.description)
            logEvent("PageArabicFontSize", value: arabicFontSize.description)
            logEvent("PageTranslationFontSize", value: translationFontSize.description)
        }
    }
}
