//
//  QuranBuilder.swift
//  Quran
//
//  Created by Afifi, Mohamed on 3/31/19.
//  Copyright © 2019 Quran.com. All rights reserved.
//

import AnnotationsService
import AppDependencies
import AudioBannerFeature
import AyahMenuFeature
import BookmarksFeature
import FeaturesSupport
import HelpFeature
import MoreMenuFeature
import NotesFeature
import QuranContentFeature
import QuranKit
import ReadingBookmarkMenuFeature
import ReadingService
import TranslationsFeature
import TranslationVerseFeature
import UIKit
import WordPointerFeature

@MainActor
public struct QuranBuilder {
    // MARK: Lifecycle

    public init(container: AppDependencies) {
        self.container = container
    }

    // MARK: Public

    public func build(input: QuranInput) -> UIViewController {
        let overlayService = VerseOverlayService()

        let reading = ReadingPreferences.shared.reading
        let quran = reading.quran
        let noteService = container.mobileSyncNoteService()
        let readingBookmarkService = container.readingBookmarkService()
        let annotationsObserver = QuranAnnotationsObserver(
            noteService: noteService,
            highlightService: container.ayahHighlightService(),
            collectionService: container.ayahBookmarkCollectionService(),
            readingBookmarkService: readingBookmarkService,
            likelyReadingBookmark: container.likelyReadingBookmark,
            quran: quran,
            overlayService: overlayService
        )
        let interactorDeps = QuranInteractor.Deps(
            overlayService: overlayService,
            ayahMenuBuilder: AyahMenuBuilder(container: container),
            moreMenuBuilder: MoreMenuBuilder(),
            helpBuilder: HelpBuilder(container: container),
            audioBannerBuilder: AudioBannerBuilder(container: container),
            wordPointerBuilder: WordPointerBuilder(container: container),
            contentBuilder: ContentBuilder(container: container, overlayService: overlayService),
            translationsSelectionBuilder: TranslationsListBuilder(container: container),
            translationVerseBuilder: TranslationVerseBuilder(container: container),
            resources: container.readingResources,
            annotationsObserver: annotationsObserver,
            analytics: container.analytics,
            ayahNotesBuilder: AyahNotesBuilder(container: container),
            bookmarkAyahsBuilder: BookmarkAyahsBuilder(container: container),
            readingBookmarks: ReaderReadingBookmarks(
                actions: ReadingBookmarkActions(service: readingBookmarkService, likely: container.likelyReadingBookmark),
                likely: container.likelyReadingBookmark,
                input: input,
                annotationsObserver: annotationsObserver,
                menuBuilder: ReadingBookmarkMenuBuilder(container: container),
                addBuilder: AddReadingBookmarkBuilder(container: container)
            )
        )
        let interactor = QuranInteractor(deps: interactorDeps, input: input)
        let viewController = QuranViewController(interactor: interactor)
        return viewController
    }

    // MARK: Internal

    let container: AppDependencies
}
