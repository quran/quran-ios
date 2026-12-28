//
//  AyahMenuBuilder.swift
//  Quran
//
//  Created by Afifi, Mohamed on 4/11/19.
//  Copyright © 2019 Quran.com. All rights reserved.
//

import AnnotationsService
import AppDependencies
import FeaturesSupport
import NoorUI
import QuranAnnotations
import QuranKit
import QuranTextKit
import UIKit

public struct AyahMenuInput {
    // MARK: Lifecycle

    public init(
        sourceView: UIView,
        sourceRect: CGRect,
        verses: [AyahNumber],
        notes: [QuranAnnotations.Note],
        highlightVerses: [AyahNumber: HighlightColor] = [:],
        bookmarkedVerses: Set<AyahNumber> = [],
        readingBookmarks: ReadingBookmarks?
    ) {
        self.sourceView = sourceView
        self.sourceRect = sourceRect
        self.verses = verses
        self.notes = notes
        self.highlightVerses = highlightVerses
        self.bookmarkedVerses = bookmarkedVerses
        self.readingBookmarks = readingBookmarks
    }

    // MARK: Internal

    let sourceView: UIView
    let sourceRect: CGRect
    let verses: [AyahNumber]
    let notes: [QuranAnnotations.Note]
    let highlightVerses: [AyahNumber: HighlightColor]
    let bookmarkedVerses: Set<AyahNumber>
    /// The reading bookmarks, or nil while they're still loading.
    let readingBookmarks: ReadingBookmarks?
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
        let readingBookmarkService = container.readingBookmarkService()
        let deps = AyahMenuViewModel.Deps(
            sourceView: input.sourceView,
            sourceRect: input.sourceRect,
            verses: input.verses,
            textRetriever: textRetriever,
            notes: input.notes,
            analytics: container.analytics,
            highlightService: container.ayahHighlightService(),
            highlightVerses: input.highlightVerses,
            bookmarkedVerses: input.bookmarkedVerses,
            readingBookmarks: input.readingBookmarks,
            readingBookmarkService: readingBookmarkService,
            readingBookmarkActions: ReadingBookmarkActions(
                service: readingBookmarkService,
                likely: container.likelyReadingBookmark
            ),
            showToast: { [weak sourceView = input.sourceView] toast in
                if let sourceView {
                    ToastPresenter.shared.showToast(toast, from: sourceView)
                }
            }
        )
        let viewModel = AyahMenuViewModel(deps: deps)
        viewModel.listener = listener
        return AyahMenuViewController(viewModel: viewModel)
    }

    // MARK: Private

    private let container: AppDependencies
}
