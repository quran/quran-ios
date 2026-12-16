#if QURAN_SYNC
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

    public func build(page: Page, pages: [Page]) -> UIViewController {
        build(target: .pages(page, pages))
    }

    public func build(ayah: AyahNumber) -> UIViewController {
        build(target: .ayah(ayah))
    }

    /// The reader bar's popover for the likely reading at `pages`, or, with `showsList`, the list of every reading
    /// bookmark that its chevron opens.
    ///
    /// - Parameters:
    ///   - toggleLikely: Sets, moves, or removes the reading the popover's button shows, as it shows it, at `pages`.
    ///     Returns whether it took the change; the popover closes when it did.
    ///   - listShown: Called when the chevron shows the list.
    public func buildBar(
        page: Page,
        pages: [Page],
        showsList: Bool,
        toggleLikely: @escaping @MainActor (ReadingBookmark, ReadingBookmarkTarget) -> Bool,
        listShown: @escaping @MainActor () -> Void
    ) -> ReadingBookmarkBarMenuViewController {
        let viewModel = ReadingBookmarkBarMenuViewModel(
            list: listViewModel(target: .pages(page, pages)),
            mode: .init(showsList: showsList),
            toggleLikely: toggleLikely,
            listShown: listShown
        )
        return ReadingBookmarkBarMenuViewController(viewModel: viewModel)
    }

    // MARK: Private

    private let container: AppDependencies

    private func build(target: ReadingBookmarkMenuViewModel.Target) -> UIViewController {
        let view = ReadingBookmarkMenuView(viewModel: listViewModel(target: target))
            .enableToastPresenter()
        return AutoUpdatingPreferredContentSizeHostingController(rootView: view)
    }

    private func listViewModel(target: ReadingBookmarkMenuViewModel.Target) -> ReadingBookmarkMenuViewModel {
        let service = container.readingBookmarkService()
        return ReadingBookmarkMenuViewModel(
            service: service,
            actions: ReadingBookmarkActions(service: service, likely: container.likelyReadingBookmark),
            target: target
        )
    }
}
#endif
