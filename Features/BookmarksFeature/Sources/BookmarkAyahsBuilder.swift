//
//  BookmarkAyahsBuilder.swift
//

import AnnotationsService
import AppDependencies
import FeaturesSupport
import NoorUI
import QuranAnnotations
import QuranKit
import UIKit
import UIx

@MainActor
public struct BookmarkAyahsBuilder {
    // MARK: Lifecycle

    public init(container: AppDependencies) {
        self.container = container
    }

    // MARK: Public

    public func build(
        verses: [AyahNumber],
        collections: [AyahBookmarkCollection]
    ) -> UIViewController {
        weak var sheet: UIViewController?
        let viewModel = BookmarkAyahsViewModel(
            verses: verses,
            collections: collections,
            ayahBookmarkCollectionService: container.ayahBookmarkCollectionService(),
            signInNudge: SyncSignInNudge(
                authenticationClient: container.authenticationClient,
                analytics: container.analytics,
                // The sheet can close before Sign In, so fall back to the screens under it.
                signInViewControllers: {
                    sheet.map { Array(sequence(first: $0, next: \.presentingViewController)) } ?? []
                }
            )
        )
        let navigationController = navigationController(viewModel: viewModel)
        // The vertical bar's side column would leave the sheet's content off-center on iPhone Duo.
        navigationController.disablesVerticalBar = true
        sheet = navigationController
        return navigationController
    }

    // MARK: Private

    private let container: AppDependencies

    private func navigationController(viewModel: BookmarkAyahsViewModel) -> BaseNavigationController {
        let viewController = BookmarkAyahsViewController(viewModel: viewModel)
        let navigationController = BaseNavigationController(rootViewController: viewController)
        // iPhone keeps the page sheet, since a form sheet is also smaller on the unfolded iPhone Duo.
        navigationController.modalPresentationStyle = UIDevice.current.userInterfaceIdiom == .pad ? .formSheet : .pageSheet
        navigationController.limitSheetWidthInCompactHeight()
        return navigationController
    }
}
