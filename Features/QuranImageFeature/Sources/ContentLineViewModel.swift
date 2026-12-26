//
//  ContentLineViewModel.swift
//
//
//  Created by Mohamed Afifi on 2026-03-29.
//

import AnnotationsService
import Combine
import ImageService
import LinePagePersistence
import NoorUI
import QuranAnnotations
import QuranGeometry
import QuranKit
import QuranTextKit
import SwiftUI
import VLogging

@MainActor
final class ContentLineViewModel: ObservableObject {
    // MARK: Lifecycle

    init(
        reading: Reading,
        page: Page,
        linePageAssetService: LinePageAssetService,
        overlayService: VerseOverlayService
    ) {
        self.reading = reading
        self.page = page
        self.linePageAssetService = linePageAssetService
        self.overlayService = overlayService
        let contentStatePreferences = QuranContentStatePreferences.shared
        showSidelines = reading.usesLinePageSidelines && contentStatePreferences.showLinePageSidelines
        showLineDividers = reading.usesLinePageDividers && contentStatePreferences.showLinePageDividers
        linePageMetrics = reading.linePageMetrics ?? .madaniLinePages(widthParameter: 1080)
        overlays = overlayService.overlays.restricted(to: page)
        undimmedVerses = overlayService.overlays.undimmedVerses(on: page)

        geometryData = LinePageGeometryData(
            metrics: linePageMetrics,
            highlightSpans: [],
            ayahMarkers: [],
            suraHeaders: [],
            sidelines: []
        )

        overlayService.$overlays
            .map { $0.restricted(to: page) }
            .removeDuplicates()
            .sink { [weak self] in self?.overlays = $0 }
            .store(in: &cancellables)

        overlayService.$overlays
            .map { $0.undimmedVerses(on: page) }
            .removeDuplicates()
            .sink { [weak self] in self?.undimmedVerses = $0 }
            .store(in: &cancellables)

        contentStatePreferences.$showLinePageSidelines
            .sink { [weak self] showSidelines in
                self?.showSidelines = reading.usesLinePageSidelines && showSidelines
            }
            .store(in: &cancellables)

        contentStatePreferences.$showLinePageDividers
            .sink { [weak self] showLineDividers in
                self?.showLineDividers = reading.usesLinePageDividers && showLineDividers
            }
            .store(in: &cancellables)

        overlayService.scrollRequests
            .sink { [weak self] in
                self?.scrollToVerseIfNeeded()
            }
            .store(in: &cancellables)
    }

    // MARK: Internal

    let page: Page

    @Published var assets: LinePageAssets?
    @Published private(set) var geometryData: LinePageGeometryData
    @Published private var overlays: VerseOverlays
    @Published private(set) var undimmedVerses: Set<AyahNumber>?
    @Published var scrollToVerse: AyahNumber?

    var highlightColorsByVerse: [AyahNumber: Color] {
        overlays.versesByHighlights().mapValues { Color($0) }
    }

    var ayahReadingBookmarks: [AyahNumber: [ReadingBookmarkIndicator]] {
        overlays.readingBookmarksByVerse
    }

    var pageReadingBookmarks: [ReadingBookmarkIndicator] {
        overlays.pageReadingBookmarks(on: page)
    }

    var readingBookmarkClearedByTap: PlacedReadingBookmark? {
        overlays.readingBookmarkClearedByTap(on: page)
    }

    var drawsAyahNumbersAndSuraHeaders: Bool {
        reading.drawsAyahNumbersAndSuraHeaders
    }

    var chromeStyle: QuranPageChromeStyle {
        QuranPageChromeStyle(reading: reading)
    }

    var wordFrames: WordFrameCollection {
        wordFrameAdapter.wordFrames(
            from: geometryData.highlightSpans,
            quran: page.quran,
            metrics: linePageMetrics,
            lineCount: geometryData.lineCount
        )
    }

    func loadLinePage() async {
        let page = page
        let linePageAssetService = linePageAssetService

        let result = await linePageAssetService.assetsForPage(page)

        switch result {
        case .available(let assets):
            let persistence = GRDBLinePagePersistence(fileURL: assets.ayahInfoDatabaseURL)
            let ayahMarkerPersistence: LinePageAyahMarkerPersistence = assets.ayahMarkerURL.map {
                GRDBLinePagePersistence(fileURL: $0)
            } ?? persistence
            self.assets = assets
            geometryData = LinePageGeometryData(
                metrics: linePageMetrics,
                lineCount: assets.lines.count,
                highlightSpans: [],
                ayahMarkers: [],
                suraHeaders: [],
                sidelines: ContentLineLayoutBuilder.geometrySidelines(from: assets)
            )

            do {
                async let highlightSpans = persistence.highlightSpans(page)
                async let ayahMarkers = ayahMarkerPersistence.ayahMarkers(page)
                async let suraHeaders = persistence.suraHeaders(page)
                let loadedHighlightSpans = try await highlightSpans
                let loadedAyahMarkers = try await ayahMarkers
                let loadedSuraHeaders = try await suraHeaders

                geometryData = LinePageGeometryData(
                    metrics: linePageMetrics,
                    lineCount: assets.lines.count,
                    highlightSpans: loadedHighlightSpans,
                    ayahMarkers: loadedAyahMarkers,
                    suraHeaders: loadedSuraHeaders,
                    sidelines: ContentLineLayoutBuilder.geometrySidelines(from: assets)
                )
            } catch {
                logger.warning("Quran Line Page: failed to load overlay data for page \(page.pageNumber): \(error)")
            }

            scrollToVerseIfNeeded()
        case .unavailable:
            logger.warning("Quran Line Page: assets unavailable for page \(page.pageNumber)")
        }
    }

    func layout(for availableSize: CGSize, showHeaderFooter: Bool) -> LinePageLayout? {
        guard let assets else {
            currentLayout = nil
            return nil
        }

        let layout = geometryEngine.layout(
            ContentLineLayoutBuilder.input(
                page: page,
                availableSize: availableSize,
                data: LinePageGeometryData(
                    metrics: linePageMetrics,
                    lineCount: assets.lines.count,
                    highlightSpans: geometryData.highlightSpans,
                    ayahMarkers: geometryData.ayahMarkers,
                    suraHeaders: geometryData.suraHeaders,
                    sidelines: geometryData.sidelines
                ),
                showHeaderFooter: showHeaderFooter,
                showSidelines: showSidelines,
                showLineDividers: showLineDividers,
                highlightedVerses: Set(highlightColorsByVerse.keys)
            )
        )
        currentLayout = layout
        return layout
    }

    func lineImage(for lineNumber: Int) -> UIImage? {
        assets?.lines.first(where: { $0.lineNumber == lineNumber })?.image
    }

    func sidelineImage(for id: String) -> UIImage? {
        assets?.sidelines.first(where: { $0.imageURL.lastPathComponent == id })?.image
    }

    /// Scrolls only while the view is on screen, so content being replaced can't use up the navigation target.
    func onAppear() {
        isVisible = true
        scrollToVerseIfNeeded()
    }

    func onDisappear() {
        isVisible = false
    }

    /// The reader scrolled the page themselves; forget the last scroll so it isn't applied again
    /// on appearance or size changes, and so the next request scrolls even to the same verse.
    func onReaderScroll() {
        // Every drag reports; publishing an unchanged nil would still redraw the page.
        if scrollToVerse != nil {
            scrollToVerse = nil
        }
    }

    func updateContentFrame(_ frame: CGRect) {
        contentFrame = frame
    }

    func verseAtGlobalPoint(_ point: CGPoint) -> AyahNumber? {
        guard let currentLayout else {
            return nil
        }
        let localPoint = CGPoint(
            x: point.x - contentFrame.minX,
            y: point.y - contentFrame.minY
        )
        return currentLayout.verse(at: localPoint)
    }

    func globalFrame(of ayahs: [AyahNumber]) -> CGRect {
        ayahs
            .compactMap { currentLayout?.selectionAnchors(for: $0) }
            .reduce(CGRect.null) { $0.union($1.start).union($1.end) }
            .offsetBy(dx: contentFrame.minX, dy: contentFrame.minY)
    }

    // MARK: Private

    private let reading: Reading
    private let overlayService: VerseOverlayService
    private let linePageAssetService: LinePageAssetService
    private let linePageMetrics: LinePageMetrics
    @Published private var showSidelines: Bool
    @Published private var showLineDividers: Bool
    private let wordFrameAdapter = LinePageWordFrameAdapter()
    private let geometryEngine = LinePageGeometryEngine()
    private var cancellables: Set<AnyCancellable> = []
    private var isVisible = false
    private var currentLayout: LinePageLayout?
    private var contentFrame: CGRect = .zero

    private func scrollToVerseIfNeededSynchronously() {
        // Wait until the view is on screen and `loadLinePage()` has the page's verse geometry.
        // With no verse to scroll to, keep the last one, like page images and translations: a later check,
        // such as the page appearing again, would otherwise drop the navigation target it just consumed.
        guard isVisible, !geometryData.highlightSpans.isEmpty, let ayah = overlayService.overlays.firstScrollingVerse() else {
            return
        }
        logger.info("Quran Line Page: scrollToVerseIfNeeded \(ayah.nonLocalizedDescription)")
        scrollToVerse = ayah
        if ayah.page == page {
            // Scroll to the navigation target once; later requests keep the reader's position.
            overlayService.consumeNavigationTarget(ayah)
        }
    }

    private func scrollToVerseIfNeeded() {
        DispatchQueue.main.async {
            self.scrollToVerseIfNeededSynchronously()
        }
    }
}
