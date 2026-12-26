import AnnotationsService
import AppDependencies
import FeaturesSupport
import NoorUI
import QuranAnnotations
import QuranKit
import SwiftUI
import UIKit
import UIx

@MainActor
public struct ReadingBookmarkMenuBuilder {
    // MARK: Lifecycle

    public init(container: AppDependencies) {
        self.container = container
    }

    // MARK: Public

    /// - Parameter undoFailed: Shows why undoing a delete changed nothing. Its toast can outlive the list.
    public func build(page: Page, pages: [Page], undoFailed: @escaping @MainActor (Error) -> Void) -> UIViewController {
        build(target: .pages(page, pages), undoFailed: undoFailed)
    }

    /// - Parameter bookmarks: The reader's bookmarks, so the list opens at its full height, or nil while they load.
    public func build(
        ayah: AyahNumber,
        bookmarks: ReadingBookmarks?,
        undoFailed: @escaping @MainActor (Error) -> Void
    ) -> UIViewController {
        build(target: .ayah(ayah), bookmarks: bookmarks, undoFailed: undoFailed)
    }

    /// The reader bar's popover for the likely reading at `pages`, or, with `showsList`, the list of every reading
    /// bookmark that its chevron opens.
    ///
    /// - Parameter toggleLikely: Changes the reading as the popover's button shows it. Returns whether it took the
    ///   change, so the popover closes.
    public func buildBar(
        page: Page,
        pages: [Page],
        showsList: Bool,
        toggleLikely: @escaping @MainActor (ReadingBookmark, ReadingBookmarkTarget) -> Bool,
        listShown: @escaping @MainActor () -> Void,
        undoFailed: @escaping @MainActor (Error) -> Void
    ) -> ReadingBookmarkBarMenuViewController {
        let viewModel = ReadingBookmarkBarMenuViewModel(
            list: listViewModel(target: .pages(page, pages), undoFailed: undoFailed),
            mode: .init(showsList: showsList),
            toggleLikely: toggleLikely,
            listShown: listShown
        )
        return ReadingBookmarkBarMenuViewController(viewModel: viewModel)
    }

    // MARK: Private

    private let container: AppDependencies

    private func build(
        target: ReadingBookmarkMenuViewModel.Target,
        bookmarks: ReadingBookmarks? = nil,
        undoFailed: @escaping @MainActor (Error) -> Void
    ) -> UIViewController {
        let viewModel = listViewModel(target: target, bookmarks: bookmarks, undoFailed: undoFailed)
        let view = ReadingBookmarkMenuView(viewModel: viewModel)
            .enableToastPresenter()
        let viewController = AutoUpdatingPreferredContentSizeHostingController(rootView: view)
        if bookmarks != nil {
            viewController.preferredContentSize = ReadingBookmarkMenuView.contentSize(for: viewModel)
        }
        return viewController
    }

    private func listViewModel(
        target: ReadingBookmarkMenuViewModel.Target,
        bookmarks: ReadingBookmarks? = nil,
        undoFailed: @escaping @MainActor (Error) -> Void
    ) -> ReadingBookmarkMenuViewModel {
        let service = container.readingBookmarkService()
        return ReadingBookmarkMenuViewModel(
            service: service,
            actions: ReadingBookmarkActions(service: service, likely: container.likelyReadingBookmark),
            target: target,
            bookmarks: bookmarks,
            undoFailed: undoFailed
        )
    }
}
