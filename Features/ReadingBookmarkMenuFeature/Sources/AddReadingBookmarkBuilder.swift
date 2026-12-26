//
//  AddReadingBookmarkBuilder.swift
//

import AnnotationsService
import AppDependencies
import FeaturesSupport
import NoorUI
import QuranAnnotations
import UIKit

@MainActor
public struct AddReadingBookmarkBuilder {
    // MARK: Lifecycle

    public init(container: AppDependencies) {
        self.container = container
    }

    // MARK: Public

    /// The sheet that adds a reading bookmark. It closes itself before calling `added` or `limitReached`.
    ///
    /// - Parameter bookmarks: The bookmarks on screen. Show the limit alert instead when their `slotsToAdd` is empty.
    /// - Parameter place: Where the new bookmark goes, or nil to only create it.
    /// - Parameter added: Takes the new bookmark, with a toast to show when it has a place.
    /// - Parameter limitReached: Called when a sync took the last free color while the sheet was open.
    public func build(
        bookmarks: ReadingBookmarks,
        place: ReadingBookmarkPlace?,
        added: @escaping @MainActor (ReadingBookmark, Toast?) -> Void,
        limitReached: @escaping @MainActor () -> Void
    ) -> UIViewController {
        let service = container.readingBookmarkService()
        weak var sheet: UIViewController?
        let closeThen: @MainActor (@escaping @MainActor () -> Void) -> Void = { action in
            guard let sheet, sheet.presentingViewController != nil, !sheet.isBeingDismissed else {
                action()
                return
            }
            sheet.dismiss(animated: true, completion: action)
        }
        let viewModel = AddReadingBookmarkViewModel(
            service: service,
            actions: ReadingBookmarkActions(service: service, likely: container.likelyReadingBookmark),
            bookmarks: bookmarks,
            place: place,
            added: { bookmark, toast in closeThen { added(bookmark, toast) } },
            limitReached: { closeThen(limitReached) }
        )
        let viewController = AddReadingBookmarkViewController(viewModel: viewModel)
        let navigationController = BaseNavigationController(rootViewController: viewController)
        viewController.configureSheet(of: navigationController)
        sheet = navigationController
        return navigationController
    }

    // MARK: Private

    private let container: AppDependencies
}
