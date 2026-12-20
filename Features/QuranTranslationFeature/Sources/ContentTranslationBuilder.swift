//
//  ContentTranslationBuilder.swift
//  Quran
//
//  Created by Afifi, Mohamed on 11/30/19.
//  Copyright © 2019 Quran.com. All rights reserved.
//

import AnnotationsService
import AppDependencies
import QuranKit
import QuranPagesFeature
import QuranTextKit
import SwiftUI
import TranslationService

public struct ContentTranslationBuilder {
    // MARK: Lifecycle

    public init(container: AppDependencies, overlayService: VerseOverlayService) {
        self.container = container
        self.overlayService = overlayService
        readerPositions = TranslationReaderPositions()
    }

    // MARK: Public

    #if QURAN_SYNC
    @MainActor
    public func build(at page: Page, onAyahNumberTapped: @escaping (AyahNumber, CGPoint) -> Void) -> some View {
        ContentTranslationView(viewModel: makeViewModel(at: page), onAyahNumberTapped: onAyahNumberTapped)
    }
    #else
    @MainActor
    public func build(at page: Page) -> some View {
        ContentTranslationView(viewModel: makeViewModel(at: page))
    }
    #endif

    /// Forgets the reader's place on pages they left.
    @MainActor
    public func visiblePagesChanged(to pages: [Page]) {
        readerPositions.visiblePagesChanged(to: pages)
    }

    /// Forgets the reader's place on every page, such as when switching between Arabic and translation.
    @MainActor
    public func forgetReaderPositions() {
        readerPositions.removeAll()
    }

    // MARK: Internal

    let readerPositions: TranslationReaderPositions

    // MARK: Private

    private let container: AppDependencies
    private let overlayService: VerseOverlayService

    @MainActor
    private func makeViewModel(at page: Page) -> ContentTranslationViewModel {
        let dataService = QuranTextDataService(
            databasesURL: container.databasesURL,
            quranFileURL: container.quranUthmaniV2Database
        )

        let localTranslationsRetriever = LocalTranslationsRetriever(databasesURL: container.databasesURL)
        let viewModel = ContentTranslationViewModel(
            localTranslationsRetriever: localTranslationsRetriever,
            dataService: dataService,
            overlayService: overlayService,
            readerPositions: readerPositions
        )
        viewModel.verses = page.verses
        return viewModel
    }
}
