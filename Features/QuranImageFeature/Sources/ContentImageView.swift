//
//  ContentImageView.swift
//
//
//  Created by Mohamed Afifi on 2024-02-10.
//

import NoorUI
import QuranAnnotations
import QuranGeometry
import QuranKit
import QuranLocalization
import QuranPagesFeature
import SwiftUI

struct ContentImageView: View {
    @StateObject var viewModel: ContentImageViewModel
    let onAyahReadingBookmarkTap: (AyahNumber, CGPoint) -> Void
    let onPageReadingBookmarkTap: (CGRect) -> Void

    var body: some View {
        VStack {
            ContentImageViewBody(
                decorations: viewModel.decorations,
                ayahReadingBookmarks: viewModel.ayahReadingBookmarks,
                pageReadingBookmarks: viewModel.pageReadingBookmarks,
                onAyahReadingBookmarkTap: onAyahReadingBookmarkTap,
                onPageReadingBookmarkTap: onPageReadingBookmarkTap,
                image: viewModel.imagePage?.image,
                page: viewModel.page,
                scrollToVerse: viewModel.scrollToVerse,
                wordFrames: viewModel.imagePage?.wordFrames,
                onReaderScroll: { viewModel.onReaderScroll() },
                onScaleChange: { viewModel.scale = $0 },
                onGlobalFrameChange: { viewModel.imageFrame = $0 }
            )
        }
        .geometryActions(
            PageGeometryActions(
                id: ObjectIdentifier(viewModel),
                word: { point in viewModel.wordAtGlobalPoint(point) },
                verse: { point in viewModel.wordAtGlobalPoint(point)?.verse },
                frame: { ayahs in viewModel.globalFrame(of: ayahs) }
            )
        )
        .onAppear { viewModel.onAppear() }
        .onDisappear { viewModel.onDisappear() }
        .task {
            await viewModel.loadImagePage()
        }
    }
}

private struct ContentImageViewBody: View {
    let decorations: ImageDecorations
    var ayahReadingBookmarks: [AyahNumber: [ReadingBookmarkIndicator]] = [:]
    var pageReadingBookmarks: [ReadingBookmarkIndicator] = []
    var onAyahReadingBookmarkTap: (AyahNumber, CGPoint) -> Void = { _, _ in }
    var onPageReadingBookmarkTap: (CGRect) -> Void = { _ in }
    let image: UIImage?
    let page: Page
    let scrollToVerse: AyahNumber?
    let wordFrames: WordFrameCollection?
    let onReaderScroll: () -> Void
    let onScaleChange: (WordFrameScale) -> Void
    let onGlobalFrameChange: (CGRect) -> Void

    var body: some View {
        let content = AdaptiveImageScrollView(
            decorations: decorations,
            ayahReadingBookmarks: ayahReadingBookmarks
        ) {
            image
        } onAyahReadingBookmarkTap: {
            onAyahReadingBookmarkTap($0, $1)
        } onScaleChange: {
            onScaleChange($0)
        } onGlobalFrameChange: {
            onGlobalFrameChange($0)
        } header: {
            header
        } footer: {
            QuranPageFooter(page: page.localizedNumber)
        }
        return content
            .font(.footnote)
            .populateReadableInsets()
            .quranScrolling(scrollToValue: scrollToVerse, onReaderScroll: onReaderScroll) { AyahScrollTarget(ayah: $0) }
    }

    private var header: some View {
        QuranPageHeader(quarterName: page.localizedQuarterName, suras: page.suras)
            .pageReadingBookmarkRibbons(page: page, bookmarks: pageReadingBookmarks, onTap: onPageReadingBookmarkTap)
    }
}

#Preview {
    let decorations = ImageDecorations(
        suraHeaders: [],
        ayahNumbers: [],
        drawsAyahNumbersAndSuraHeaders: false,
        chromeStyle: .green,
        wordFrames: WordFrameCollection(frames: [])
    )

    ContentImageViewBody(
        decorations: decorations,
        image: UIImage(contentsOfFile: testResourceURL("images/page604.png").path)!,
        page: Quran.hafsMadani1405.pages[603],
        scrollToVerse: nil,
        wordFrames: nil,
        onReaderScroll: {},
        onScaleChange: { _ in },
        onGlobalFrameChange: { _ in }
    )
    .themedBackground()
    .populateReadableInsets()
    .ignoresSafeArea()
    .environment(\.themeStyle, .calm)
}
