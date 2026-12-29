//
//  BookmarkCollectionsViewController.swift
//

import Combine
import Localization
import NoorUI
import SwiftUI
import UIx

final class BookmarkCollectionsViewController: UIHostingController<BookmarkCollectionsView> {
    init(viewModel: BookmarkCollectionsViewModel) {
        self.viewModel = viewModel
        super.init(rootView: BookmarkCollectionsView(viewModel: viewModel))
        title = l("tab.bookmarks")
        configureEditButton()
    }

    @available(*, unavailable)
    @MainActor
    dynamic required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        // Shows behind the page until its list has loaded.
        view.backgroundColor = .systemGroupedBackground
    }

    private var currentEditMode: EditMode? {
        viewModel.hasLoaded && viewModel.hasDeletableItems ? viewModel.editMode : nil
    }

    private let viewModel: BookmarkCollectionsViewModel
    private var editController: NavigationEditModeController?

    private func configureEditButton() {
        editController = NavigationEditModeController(
            navigationItem: navigationItem,
            reload: viewModel.objectWillChange.eraseToAnyPublisher(),
            editMode: Binding(
                get: { [weak self] in self?.currentEditMode },
                set: { [weak self] value in self?.viewModel.editMode = value ?? .inactive }
            ),
            // The tab changed the most in 3.1, so it keeps a way to its help page that can't be closed.
            idleItems: [NavigationBarButton.help { [weak self] in self?.viewModel.openTabHelp() }]
        )
    }
}
