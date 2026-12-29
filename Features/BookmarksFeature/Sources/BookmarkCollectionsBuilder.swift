//
//  BookmarkCollectionsBuilder.swift
//

import AnnotationsService
import AppDependencies
import FeaturesSupport
import HelpFeature
import QuranKit
import ReadingBookmarkMenuFeature
import UIKit

@MainActor
struct BookmarkCollectionsBuilder {
    let container: AppDependencies

    func build(
        withListener listener: QuranNavigator,
        navigationController: UINavigationController
    ) -> UIViewController {
        let collectionService = container.ayahBookmarkCollectionService()
        let highlightService = container.ayahHighlightService()
        // Help opens over the tab, whichever of its pages asks for it.
        let openHelp: (HelpTopic) -> Void = { [container, weak navigationController] topic in
            guard let navigationController else {
                return
            }
            HelpBuilder(container: container).present(topic, from: navigationController)
        }
        let ayahSetBuilder = AyahSetBuilder(
            ayahBookmarkCollectionService: collectionService,
            ayahHighlightService: highlightService,
            quranTextDataService: container.textDataService(),
            navigateToAyah: { [weak listener] ayah in
                listener?.navigateTo(ayah: ayah, lastPage: nil)
            },
            openHelp: openHelp
        )
        let viewModel = BookmarkCollectionsViewModel(
            authenticationClient: container.authenticationClient,
            quranDataService: container.quranDataService,
            ayahBookmarkCollectionService: collectionService,
            ayahHighlightService: highlightService,
            readingBookmarkService: container.readingBookmarkService(),
            likelyReadingBookmark: container.likelyReadingBookmark,
            addReadingBookmarkBuilder: AddReadingBookmarkBuilder(container: container),
            ayahSetBuilder: ayahSetBuilder,
            signInNudge: SyncSignInNudge(
                authenticationClient: container.authenticationClient,
                analytics: container.analytics,
                signInViewControllers: { [weak navigationController] in navigationController.map { [$0] } ?? [] }
            ),
            analytics: container.analytics,
            navigationController: navigationController,
            navigateToReadingBookmark: { [weak listener] readingBookmark in
                listener?.navigateTo(readingBookmark: readingBookmark)
            },
            openHelp: openHelp
        )
        return BookmarkCollectionsViewController(viewModel: viewModel)
    }
}
