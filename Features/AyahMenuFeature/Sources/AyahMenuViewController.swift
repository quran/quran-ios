//
//  AyahMenuViewController.swift
//  Quran
//
//  Created by Afifi, Mohamed on 4/11/19.
//  Copyright © 2019 Quran.com. All rights reserved.
//

import NoorUI
import UIKit
import UIx

final class AyahMenuViewController: UIViewController {
    // MARK: Lifecycle

    init(viewModel: AyahMenuViewModel) {
        self.viewModel = viewModel
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        readingBookmarksTask?.cancel()
    }

    // MARK: Public

    override func preferredContentSizeDidChange(forChildContentContainer container: UIContentContainer) {
        super.preferredContentSizeDidChange(forChildContentContainer: container)
        preferredContentSize = container.preferredContentSize
    }

    // MARK: Internal

    override func viewDidLoad() {
        super.viewDidLoad()

        let view = AyahMenuView(dataObject: makeDataObject())
        let hostingController = AutoUpdatingPreferredContentSizeHostingController(rootView: view)
        addFullScreenChild(hostingController)
        preferredContentSize = view.contentSize

        readingBookmarksTask = Task { [weak self, viewModel] in
            if await viewModel.loadReadingBookmarks(), let self {
                hostingController.rootView = AyahMenuView(dataObject: makeDataObject())
            }
        }
    }

    // MARK: Private

    private let viewModel: AyahMenuViewModel
    private var readingBookmarksTask: Task<Void, Never>?

    private func makeDataObject() -> AyahMenuUI.DataObject {
        let actions = AyahMenuUI.Actions(
            play: { [weak self] in self?.viewModel.play() },
            repeatVerses: { [weak self] in self?.viewModel.repeatVerses() },
            highlight: { [weak self] color in await self?.viewModel.highlight(color: color) },
            removeHighlight: { [weak self] in await self?.viewModel.removeHighlight() },
            bookmark: { [weak self] in self?.viewModel.bookmark() },
            addNote: { [weak self] in await self?.viewModel.editNote() },
            showTranslation: { [weak self] in self?.viewModel.showTranslation() },
            share: { [weak self] in await self?.viewModel.share() },
            toggleReadingBookmark: { [weak self] in await self?.viewModel.toggleReadingBookmark() },
            showReadingBookmarkMenu: { [weak self] in self?.viewModel.showReadingBookmarkMenu() }
        )
        return AyahMenuUI.DataObject(
            title: viewModel.title,
            state: viewModel.noteState,
            notesTitle: viewModel.notesTitle,
            isInCollection: viewModel.isInCollection,
            selectedHighlightColor: viewModel.selectedHighlightColor,
            isHighlighted: viewModel.isHighlighted,
            playSubtitle: viewModel.playSubtitle,
            repeatSubtitle: viewModel.repeatSubtitle,
            actions: actions,
            isTranslationView: viewModel.isTranslationView,
            readingBookmarkState: viewModel.readingBookmarkState
        )
    }
}
