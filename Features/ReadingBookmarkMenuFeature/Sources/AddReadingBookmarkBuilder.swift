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

    /// The sheet closes itself before calling `added`, or `limitReached` when a sync took the last free color.
    ///
    /// - Parameter bookmarks: Their `slotsToAdd` can't be empty.
    public func build(
        bookmarks: ReadingBookmarks,
        place: ReadingBookmarkPlace?,
        added: @escaping @MainActor (ReadingBookmark, Toast?) -> Void,
        limitReached: @escaping @MainActor () -> Void,
        undoFailed: @escaping @MainActor (Error) -> Void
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
            limitReached: { closeThen(limitReached) },
            undoFailed: undoFailed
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
