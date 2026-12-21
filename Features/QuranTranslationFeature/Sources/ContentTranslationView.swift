//
//  ContentTranslationView.swift
//
//
//  Created by Mohamed Afifi on 2023-12-29.
//

import NoorUI
import QuranKit
import QuranPagesFeature
import QuranText
import SwiftUI
import UIx
import Utilities

public struct ContentTranslationView: View {
    @StateObject var viewModel: ContentTranslationViewModel

    private let onAyahNumberTapped: ((AyahNumber, CGPoint) -> Void)?

    /// A `nil` `onAyahNumberTapped` shows the verse numbers without making them tappable.
    public init(viewModel: @autoclosure @escaping () -> ContentTranslationViewModel, onAyahNumberTapped: ((AyahNumber, CGPoint) -> Void)?) {
        _viewModel = StateObject(wrappedValue: viewModel())
        self.onAyahNumberTapped = onAyahNumberTapped
    }

    @ViewBuilder
    private var content: some View {
        ContentTranslationViewBody(
            items: viewModel.items(quranFont: viewModel.reading.quranFont),
            arabicFontSize: viewModel.arabicFontSize,
            translationFontSize: viewModel.translationFontSize,
            highlights: viewModel.highlights,
            scrollToItem: viewModel.scrollToItem,
            onReaderScroll: { viewModel.onReaderScroll() },
            tracker: viewModel.tracker,
            footnote: $viewModel.footnote,
            openURL: { viewModel.openURL($0) },
            onAyahNumberTapped: onAyahNumberTapped
        )
    }

    public var body: some View {
        content
            .geometryActions(
                PageGeometryActions(
                    id: ObjectIdentifier(viewModel),
                    word: { _ in nil },
                    verse: { point in viewModel.ayahAtPoint(point) }
                )
            )
            .onAppear { viewModel.onAppear() }
            .onDisappear { viewModel.onDisappear() }
            .task(id: Pair(viewModel.verses, viewModel.selectedTranslations)) {
                await viewModel.load()
            }
    }
}

private struct ContentTranslationViewBody: View {
    let items: [TranslationItem]

    let arabicFontSize: FontSize
    let translationFontSize: FontSize
    let highlights: [AyahNumber: Color]
    let scrollToItem: TranslationItemId?
    let onReaderScroll: () -> Void
    let tracker: CollectionTracker<TranslationItemId>

    @Binding var footnote: TranslationFootnote?

    let openURL: (TranslationURL) -> Void
    let onAyahNumberTapped: ((AyahNumber, CGPoint) -> Void)?

    var body: some View {
        List {
            ForEach(items) { item in
                item.view(onAyahNumberTapped: onAyahNumberTapped)
            }
        }
        .listStyle(.plain)
        .environment(\.defaultMinListRowHeight, 1)
        .populateReadableInsets()
        .openTranslationURL(openURL)
        .trackCollection(with: tracker)
        // Links in the footnote, like its verse references, open through the same handler as the page's.
        .sheet(item: $footnote) { $0.openTranslationURL(openURL) }
        .quranScrolling(scrollToValue: scrollToItem, onReaderScroll: onReaderScroll) { item in
            items.contains { $0.id == item } ? item : nil
        }
    }
}
