#if QURAN_SYNC
import AnnotationsService
import AppDependencies
import FeaturesSupport
import NoorUI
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
    ///   - toggleLikely: Sets, moves, or removes the likely reading at `pages`. The popover closes after it.
    ///   - listShown: Called when the chevron shows the list.
    public func buildBar(
        page: Page,
        pages: [Page],
        showsList: Bool,
        toggleLikely: @escaping @MainActor () -> Void,
        listShown: @escaping @MainActor () -> Void
    ) -> UIViewController {
        let viewModel = ReadingBookmarkBarMenuViewModel(
            list: listViewModel(target: .pages(page, pages)),
            mode: showsList ? .list : .button,
            toggleLikely: toggleLikely,
            listShown: listShown
        )
        let view = ReadingBookmarkBarMenuView(viewModel: viewModel)
            .enableToastPresenter()
        return AutoUpdatingPreferredContentSizeHostingController(rootView: view)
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
