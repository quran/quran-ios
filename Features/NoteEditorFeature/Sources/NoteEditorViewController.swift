//
//  NoteEditorViewController.swift
//  Quran
//
//  Created by Afifi, Mohamed on 12/20/20.
//  Copyright © 2020 Quran.com. All rights reserved.
//

import Combine
import NoorUI
import SwiftUI
import UIKit
import VLogging

final class NoteEditorViewController: BaseViewController, UIAdaptivePresentationControllerDelegate {
    // MARK: Lifecycle

    init(viewModel: NoteEditorViewModel) {
        self.viewModel = viewModel
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: Internal

    override var supportedInterfaceOrientations: UIInterfaceOrientationMask {
        traitCollection.userInterfaceIdiom == .pad ? .all : .portrait
    }

    override func viewDidLoad() {
        super.viewDidLoad()

        presentationController?.delegate = self
        addFullScreenChild(buildNavigationController())
        observeErrors()
        observeTextLengthLimitErrors()
        observeBarButtonStates()

        Task {
            do {
                editorController.rootView = editorView(note: try await viewModel.fetchNote())
            } catch {
                loadError = error
                showLoadErrorIfPossible()
            }
        }
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        hasAppeared = true
        showLoadErrorIfPossible()
    }

    func presentationControllerShouldDismiss(_ presentationController: UIPresentationController) -> Bool {
        viewModel.allowsInteractiveDismissal
    }

    func presentationControllerDidAttemptToDismiss(_ presentationController: UIPresentationController) {
        cancel()
    }

    func presentationControllerDidDismiss(_ presentationController: UIPresentationController) {
        viewModel.listener?.noteEditorDidDismissInteractively()
    }

    // MARK: Private

    private let viewModel: NoteEditorViewModel
    private var cancellables: Set<AnyCancellable> = []
    private lazy var cancelButton = NavigationBarButton.cancel { [weak self] in
        self?.cancel()
    }

    private lazy var doneButton = NavigationBarButton.done { [weak self] in
        self?.done()
    }

    private lazy var editorController = UIHostingController(rootView: editorView(note: nil))
    private var hasAppeared = false
    private var loadError: Error?

    /// UIKit drops an alert presented while the sheet is still opening, so an early failure waits for it.
    private func showLoadErrorIfPossible() {
        guard hasAppeared, let loadError else {
            return
        }
        self.loadError = nil
        showErrorAlert(error: loadError)
    }

    private func observeBarButtonStates() {
        viewModel.$isSaving
            .combineLatest(viewModel.$editableNote)
            .sink { [weak self] isSaving, editableNote in
                self?.cancelButton.isEnabled = !isSaving
                self?.doneButton.isEnabled = editableNote != nil && !isSaving
            }
            .store(in: &cancellables)
    }

    private func observeErrors() {
        viewModel.$error
            .compactMap { $0 }
            .sink { [weak self] error in
                self?.showErrorAlert(error: error)
            }
            .store(in: &cancellables)
    }

    private func observeTextLengthLimitErrors() {
        viewModel.$textLengthLimitError
            .compactMap { $0 }
            .sink { [weak self] error in
                self?.showNoteLengthLimitAlert(error)
            }
            .store(in: &cancellables)
    }

    private func editorView(note: EditableNote?) -> NoteEditorView {
        let delete: @MainActor @Sendable () async -> Void = { [weak self] in await self?.delete() }
        return NoteEditorView(
            note: note,
            done: { [weak self] in self?.done() },
            delete: viewModel.canDeleteNote ? delete : nil
        )
    }

    private func buildNavigationController() -> UINavigationController {
        let navigationItem = editorController.navigationItem
        navigationItem.largeTitleDisplayMode = .never
        navigationItem.titleView = buildTitleLabel()
        // iPhone Duo's vertical bar stacks the leading item above the trailing one: Cancel above Done.
        navigationItem.leftBarButtonItem = cancelButton
        navigationItem.rightBarButtonItem = doneButton

        let navigationController = UINavigationController(rootViewController: editorController)
        // The editor's background shows through the bar.
        let appearance = UINavigationBarAppearance()
        appearance.configureWithTransparentBackground()

        navigationController.navigationBar.standardAppearance = appearance
        navigationController.navigationBar.scrollEdgeAppearance = appearance
        navigationController.navigationBar.compactAppearance = appearance
        return navigationController
    }

    private func buildTitleLabel() -> UILabel {
        let title: MultipartText = "\(ayahRanges: viewModel.ayahRanges)"
        let label = UILabel()
        // Stops growing past the largest non-accessibility size, like the system's navigation titles. The bar doesn't
        // make room for a label that grows while the editor is open, so it would cut the title off.
        label.attributedText = title.attributedString(ofSize: .body, maximumContentSizeCategory: .extraExtraExtraLarge)
        label.accessibilityLabel = title.accessibilityText
        return label
    }

    private func done() {
        guard viewModel.canDismissNote else {
            showMinimumLengthAlert()
            return
        }

        Task {
            await viewModel.commitEditsAndExit(dismissOnSave: true)
        }
    }

    private func cancel() {
        guard !viewModel.isBusy else {
            return
        }
        if viewModel.cancel() {
            return
        }
        logger.info("NoteEditor: confirm discarding changes")
        confirmDiscardNoteChanges(sourceItem: cancelButton) { [weak self] in
            self?.viewModel.discardChangesAndExit()
        }
    }

    private func delete() async {
        guard !viewModel.isBusy else {
            return
        }
        logger.info("NoteEditor: delete note")
        if viewModel.hasNoteText {
            logger.info("NoteEditor: confirm note deletion")
            confirmDeleteNote()
        } else {
            await viewModel.forceDelete()
        }
    }

    private func confirmDeleteNote() {
        let delete = {
            await self.viewModel.forceDelete()
        }
        confirmSyncedNoteDelete(delete: delete, cancel: { })
    }

    private func showMinimumLengthAlert() {
        showNoteMinimumLengthAlert(minimumLength: viewModel.minimumNoteBodyLength)
    }
}
