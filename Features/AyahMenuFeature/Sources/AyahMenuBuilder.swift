//
//  AyahMenuBuilder.swift
//  Quran
//
//  Created by Afifi, Mohamed on 4/11/19.
//  Copyright © 2019 Quran.com. All rights reserved.
//

import AnnotationsService
import AppDependencies
import NoorUI
import QuranAnnotations
import QuranKit
import QuranTextKit
#if QURAN_SYNC
import FeaturesSupport
#endif
import UIKit

public struct AyahMenuInput {
    // MARK: Lifecycle

    #if QURAN_SYNC
    public init(
        sourceView: UIView,
        pointInView: CGPoint,
        verses: [AyahNumber],
        notes: [QuranAnnotations.Note],
        highlightVerses: [AyahNumber: HighlightColor] = [:],
        bookmarkedVerses: Set<AyahNumber> = [],
        readingBookmarks: [ReadingBookmark]?
    ) {
        self.sourceView = sourceView
        self.pointInView = pointInView
        self.verses = verses
        self.notes = notes
        self.highlightVerses = highlightVerses
        self.bookmarkedVerses = bookmarkedVerses
        self.readingBookmarks = readingBookmarks
    }
    #else
    public init(
        sourceView: UIView,
        pointInView: CGPoint,
        verses: [AyahNumber],
        notes: [QuranAnnotations.Note]
    ) {
        self.sourceView = sourceView
        self.pointInView = pointInView
        self.verses = verses
        self.notes = notes
    }
    #endif

    // MARK: Internal

    let sourceView: UIView
    let pointInView: CGPoint
    let verses: [AyahNumber]
    let notes: [QuranAnnotations.Note]
    #if QURAN_SYNC
    let highlightVerses: [AyahNumber: HighlightColor]
    let bookmarkedVerses: Set<AyahNumber>
    /// Every reading bookmark slot, or nil while they're still loading.
    let readingBookmarks: [ReadingBookmark]?
    #endif
}

@MainActor
public struct AyahMenuBuilder {
    // MARK: Lifecycle

    public init(container: AppDependencies) {
        self.container = container
    }

    // MARK: Public

    public func build(withListener listener: AyahMenuListener, input: AyahMenuInput) -> UIViewController {
        let textRetriever = ShareableVerseTextRetriever(
            databasesURL: container.databasesURL,
            quranFileURL: container.quranUthmaniV2Database
        )
        #if QURAN_SYNC
        let deps = AyahMenuViewModel.Deps(
            sourceView: input.sourceView,
            pointInView: input.pointInView,
            verses: input.verses,
            textRetriever: textRetriever,
            notes: input.notes,
            analytics: container.analytics,
            highlightService: container.ayahHighlightService(),
            highlightVerses: input.highlightVerses,
            bookmarkedVerses: input.bookmarkedVerses,
            readingBookmarks: input.readingBookmarks,
            readingBookmarkActions: ReadingBookmarkActions(
                service: container.readingBookmarkService(),
                likely: container.likelyReadingBookmark
            ),
            showToast: { [weak sourceView = input.sourceView] toast in
                if let sourceView {
                    ToastPresenter.shared.showToast(toast, from: sourceView)
                }
            }
        )
        #else
        let deps = AyahMenuViewModel.Deps(
            sourceView: input.sourceView,
            pointInView: input.pointInView,
            verses: input.verses,
            textRetriever: textRetriever,
            notes: input.notes,
            analytics: container.analytics,
            noteService: container.noteService()
        )
        #endif
        let viewModel = AyahMenuViewModel(deps: deps)
        viewModel.listener = listener
        return AyahMenuViewController(viewModel: viewModel)
    }

    // MARK: Private

    private let container: AppDependencies
}
