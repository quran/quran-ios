//
//  ContentLineView.swift
//
//
//  Created by Mohamed Afifi on 2026-03-29.
//

import NoorUI
import QuranAnnotations
import QuranGeometry
import QuranKit
import QuranLocalization
import QuranPagesFeature
import SwiftUI
import UIKit
import UIx

struct ContentLineView: View {
    @StateObject var viewModel: ContentLineViewModel
    let onAyahReadingBookmarkTap: (AyahNumber) -> Void
    let onPageReadingBookmarkAction: (PageReadingBookmarkRibbonsAction) -> Void

    var body: some View {
        let content = ContentLineViewBody(
            page: viewModel.page,
            layoutForSize: { viewModel.layout(for: $0, showHeaderFooter: false) },
            scrollToVerse: viewModel.scrollToVerse,
            onReaderScroll: { viewModel.onReaderScroll() },
            wordFrames: viewModel.wordFrames,
            highlightColorsByVerse: viewModel.highlightColorsByVerse,
            undimmedVerses: viewModel.undimmedVerses,
            ayahReadingBookmarks: viewModel.ayahReadingBookmarks,
            pageReadingBookmarks: viewModel.pageReadingBookmarks,
            readingBookmarkClearedByTap: viewModel.readingBookmarkClearedByTap,
            drawsAyahNumbersAndSuraHeaders: viewModel.drawsAyahNumbersAndSuraHeaders,
            chromeStyle: viewModel.chromeStyle,
            imageForLine: viewModel.lineImage(for:),
            imageForSideline: viewModel.sidelineImage(for:),
            onAyahReadingBookmarkTap: onAyahReadingBookmarkTap,
            onPageReadingBookmarkAction: onPageReadingBookmarkAction,
            onGlobalFrameChange: viewModel.updateContentFrame
        )
        return content
            .geometryActions(
                PageGeometryActions(
                    id: ObjectIdentifier(viewModel),
                    word: { _ in nil },
                    verse: { point in viewModel.verseAtGlobalPoint(point) },
                    frame: { ayahs in viewModel.globalFrame(of: ayahs) }
                )
            )
            .onAppear { viewModel.onAppear() }
            .onDisappear { viewModel.onDisappear() }
            .task {
                await viewModel.loadLinePage()
            }
    }
}

private struct ContentLineViewBody: View {
    // MARK: Internal

    let page: Page
    let layoutForSize: (CGSize) -> LinePageLayout?
    let scrollToVerse: AyahNumber?
    let onReaderScroll: () -> Void
    let wordFrames: WordFrameCollection
    let highlightColorsByVerse: [AyahNumber: Color]
    let undimmedVerses: Set<AyahNumber>?
    let ayahReadingBookmarks: [AyahNumber: [ReadingBookmarkIndicator]]
    let pageReadingBookmarks: [ReadingBookmarkIndicator]
    let readingBookmarkClearedByTap: PlacedReadingBookmark?
    let drawsAyahNumbersAndSuraHeaders: Bool
    let chromeStyle: QuranPageChromeStyle
    let imageForLine: (Int) -> UIImage?
    let imageForSideline: (String) -> UIImage?
    let onAyahReadingBookmarkTap: (AyahNumber) -> Void
    let onPageReadingBookmarkAction: (PageReadingBookmarkRibbonsAction) -> Void
    let onGlobalFrameChange: (CGRect) -> Void

    var body: some View {
        AdaptiveQuranScrollView {
            QuranPageHeader(
                quarterName: page.localizedQuarterName,
                suras: page.suras
            )
            .pageReadingBookmarkRibbons(
                page: page,
                bookmarks: pageReadingBookmarks,
                clearedByTap: readingBookmarkClearedByTap,
                onAction: onPageReadingBookmarkAction
            )
        } footer: {
            QuranPageFooter(page: page.localizedNumber)
        } content: { availableContentSize in
            lineCanvas(layoutForSize(availableContentSize))
        }
        .font(.footnote)
        .populateReadableInsets()
        .themedBackground()
        .quranScrolling(scrollToValue: scrollToVerse, onReaderScroll: onReaderScroll) { AyahScrollTarget(ayah: $0) }
    }

    // MARK: Private

    @Environment(\.quranPageColorScheme) private var quranPageColorScheme
    @Environment(\.themeColors) private var themeColors
    @Environment(\.displayScale) private var displayScale
    @State private var pressedReadingBookmarkAyah: AyahNumber?

    private var chromePalette: QuranPageChromePalette {
        chromeStyle.palette(for: quranPageColorScheme, text: themeColors.text)
    }

    private func lineCanvas(_ layout: LinePageLayout?) -> some View {
        ZStack(alignment: .topLeading) {
            Color.clear
                .frame(
                    width: layout?.contentSize.width ?? 0,
                    height: layout?.contentSize.height ?? 0
                )

            if let layout {
                AyahScrollAnchorsView(wordFrames: wordFrames, layout: layout)

                // Behind the line images, so underlines never cover Quran text.
                AyahReadingBookmarkUnderlines(
                    markers: markerPlacements(layout),
                    bookmarks: ayahReadingBookmarks,
                    pressedAyah: pressedReadingBookmarkAyah
                )

                lineImages(layout)
                lineDividers(layout)

                sidelines(layout)
                suraHeaders(layout)
                highlights(layout)
                ayahMarkers(layout)
                ayahDim(layout)
            }
        }
        .frame(
            width: layout?.contentSize.width ?? 0,
            height: layout?.contentSize.height ?? 0,
            alignment: .topLeading
        )
        .allowsHitTesting(false)
        .overlay {
            if let layout {
                AyahReadingBookmarkTargets(
                    markers: markerPlacements(layout),
                    bookmarks: ayahReadingBookmarks,
                    pressedAyah: $pressedReadingBookmarkAyah,
                    onTap: onAyahReadingBookmarkTap
                )
            }
        }
        .environment(\.layoutDirection, .leftToRight)
        .onGlobalFrameChanged(onGlobalFrameChange)
    }

    private func markerPlacements(_ layout: LinePageLayout) -> [AyahMarkerPlacement] {
        layout.ayahMarkerPlacements.map {
            AyahMarkerPlacement(ayah: $0.marker.ayah, frame: $0.frame)
        }
    }

    @ViewBuilder
    private func sidelines(_ layout: LinePageLayout) -> some View {
        ForEach(layout.sidelinePlacements, id: \.sideline.id) { placement in
            if let image = imageForSideline(placement.sideline.id) {
                QuranThemedImage(image: image)
                    .placed(in: placement.frame)
            }
        }
    }

    @ViewBuilder
    private func suraHeaders(_ layout: LinePageLayout) -> some View {
        if drawsAyahNumbersAndSuraHeaders {
            ForEach(layout.suraHeaderPlacements, id: \.header.sura) { placement in
                SuraHeaderView(tint: chromePalette.header)
                    .placed(in: placement.frame)
            }
        }
    }

    /// Line pages have no word pointer, so every undimmed verse is highlighted and has highlight rects.
    @ViewBuilder
    private func ayahDim(_ layout: LinePageLayout) -> some View {
        if let undimmedVerses {
            QuranAyahDim(
                cutouts: layout.highlightRects
                    .filter { undimmedVerses.contains($0.ayah) }
                    .map(\.rect)
            )
        }
    }

    private func highlights(_ layout: LinePageLayout) -> some View {
        let rectsByVerse = Dictionary(grouping: layout.highlightRects, by: \.ayah)
        let verses = rectsByVerse.keys
            .filter { highlightColorsByVerse[$0] != nil }
            .sorted()
        return ForEach(verses, id: \.self) { verse in
            if let color = highlightColorsByVerse[verse], let rects = rectsByVerse[verse] {
                QuranHighlightShape(lineRects: rects.map(\.rect))
                    .fill(color)
            }
        }
    }

    @ViewBuilder
    private func ayahMarkers(_ layout: LinePageLayout) -> some View {
        if drawsAyahNumbersAndSuraHeaders {
            ForEach(layout.ayahMarkerPlacements, id: \.marker.ayah) { placement in
                AyahNumberView(number: placement.marker.ayah.ayah, palette: chromePalette)
                    .placed(in: placement.frame)
            }
        }
    }

    private func lineImages(_ layout: LinePageLayout) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(layout.lineFrames.enumerated()), id: \.element.lineNumber) { item in
                let lineFrame = item.element
                let previousLineMaxY = item.offset == 0 ? 0 : layout.lineFrames[item.offset - 1].imageFrame.maxY
                let topPadding = lineFrame.imageFrame.minY - previousLineMaxY

                Group {
                    if let image = imageForLine(lineFrame.lineNumber) {
                        QuranThemedImage(image: image)
                    } else {
                        Color.clear
                    }
                }
                .frame(
                    width: lineFrame.imageFrame.width,
                    height: lineFrame.imageFrame.height,
                    alignment: .topLeading
                )
                .padding(.top, topPadding)
                .id(lineFrame.lineNumber)
            }
        }
        .padding(.leading, layout.pageFrame.minX)
        .frame(
            width: layout.contentSize.width,
            height: layout.contentSize.height,
            alignment: .topLeading
        )
    }

    private func lineDividers(_ layout: LinePageLayout) -> some View {
        ForEach(layout.lineDividers, id: \.lineNumber) { divider in
            // Drawn as ink, so dividers get the same theme tint as the line images.
            Color.black
                .invertThemedColorIfNeeded()
                .placed(in: hairlineFrame(for: divider.frame))
        }
    }

    /// One device pixel tall at the top of the divider frame, snapped to the pixel grid so it stays crisp.
    private func hairlineFrame(for frame: CGRect) -> CGRect {
        let scale = max(displayScale, 1)
        return CGRect(
            x: frame.minX,
            y: (frame.minY * scale).rounded() / scale,
            width: frame.width,
            height: 1 / scale
        )
    }
}
