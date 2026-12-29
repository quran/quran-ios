//
//  TranslationVerseView.swift
//
//
//  Created by Mohamed Afifi on 2024-02-01.
//

import NoorUI
import QuranKit
import QuranTranslationFeature
import SwiftUI

struct TranslationVerseView: View {
    // MARK: Lifecycle

    init(viewModel: TranslationVerseViewModel) {
        _viewModel = StateObject(wrappedValue: viewModel)
        pages = viewModel.verses.map(VersePage.init)
    }

    // MARK: Internal

    var body: some View {
        PageViewController(
            transitionStyle: .scroll,
            navigationOrientation: .horizontal,
            interPageSpacing: ContentDimension.interPageSpacing,
            animated: true,
            selection: selection
        ) {
            ForEach(pages) { page in
                content(for: page.verse)
                    .environment(\.layoutDirection, layoutDirection)
                    // Unlike the reader's pager, this one doesn't ignore the safe area.
                    .pageInsideSafeArea()
            }
        }
        // Page through verses in Quran reading order, like the reader.
        .environment(\.layoutDirection, .rightToLeft)
        .themedBackground()
        .themedForeground()
        .populateThemeStyle()
        // Quiet forces a dark interface style, so without this its sheet is black over the reader's gray page.
        .appearanceModeThemeColors()
    }

    // MARK: Private

    private struct VersePage: Identifiable, Equatable {
        let verse: AyahNumber

        var id: AyahNumber { verse }
    }

    @StateObject private var viewModel: TranslationVerseViewModel
    @Environment(\.layoutDirection) private var layoutDirection

    private let pages: [VersePage]

    private var selection: Binding<VersePage> {
        Binding(
            get: { VersePage(verse: viewModel.currentVerse) },
            set: { viewModel.currentVerse = $0.verse }
        )
    }

    @ViewBuilder
    private func content(for verse: AyahNumber) -> some View {
        // This standalone verse sheet has no ayah-menu presentation.
        ContentTranslationView(viewModel: viewModel.translationViewModel(for: verse), onAyahNumberTapped: nil)
    }
}
