//
//  AyahNotesViewController.swift
//

import Combine
import NoorUI
import NoteEditorFeature
import QuranAnnotations
import SwiftUI
import UIKit
import UIx

@MainActor
final class AyahNotesViewController: SheetHostingController<AyahNotesView>, NoteEditorListener {
    // MARK: Lifecycle

    init(
        viewModel: AyahNotesViewModel,
        noteEditorBuilder: NoteEditorBuilder,
        presentsNewNote: Bool,
        addAction: @escaping @MainActor @Sendable () -> Void,
        editAction: @escaping @MainActor @Sendable (Note) -> Void
    ) {
        self.viewModel = viewModel
        self.noteEditorBuilder = noteEditorBuilder
        shouldPresentNewNote = presentsNewNote
        super.init(rootView: AyahNotesView(
            viewModel: viewModel,
            addAction: addAction,
            editAction: editAction
        ))

        configureTitle()
        navigationItem.largeTitleDisplayMode = .never
        navigationItem.leftBarButtonItem = NavigationBarButton.close { [weak self] in
            self?.dismiss(animated: true)
        }
        configureEditButton()
    }

    @available(*, unavailable)
    dynamic required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: Internal

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)

        guard shouldPresentNewNote else {
            return
        }
        shouldPresentNewNote = false
        isFirstNoteEditorOpen = true
        addNote()
    }

    func addNote() {
        presentNoteEditor(mode: .create(verses: viewModel.verses))
    }

    func editNote(_ note: Note) {
        presentNoteEditor(mode: .edit(note))
    }

    func dismissNoteEditor() {
        guard isFirstNoteEditorOpen else {
            dismiss(animated: true)
            return
        }
        isFirstNoteEditorOpen = false
        // The editor stays up while the database answers, and another tap could save the note again.
        presentedViewController?.view.isUserInteractionEnabled = false
        Task {
            if await viewModel.hasStoredNotes() {
                dismiss(animated: true)
            } else {
                // From the presenter, so the editor and this sheet close in one animation.
                presentingViewController?.dismiss(animated: true)
            }
        }
    }

    func noteEditorDidDismissInteractively() {
        guard isFirstNoteEditorOpen else {
            return
        }
        isFirstNoteEditorOpen = false
        Task {
            if await !viewModel.hasStoredNotes() {
                presentingViewController?.dismiss(animated: true)
            }
        }
    }

    // MARK: Private

    private let viewModel: AyahNotesViewModel
    private let noteEditorBuilder: NoteEditorBuilder
    private var shouldPresentNewNote: Bool
    /// Whether the editor this sheet opened with is showing. Backing out of it closes the sheet too, unless there
    /// are notes to list.
    private var isFirstNoteEditorOpen = false
    private var editController: NavigationEditModeController?

    private var currentEditMode: EditMode? {
        viewModel.notes.isEmpty ? nil : viewModel.editMode
    }

    private func configureEditButton() {
        editController = NavigationEditModeController(
            navigationItem: navigationItem,
            reload: viewModel.objectWillChange.eraseToAnyPublisher(),
            editMode: Binding(
                get: { [weak self] in self?.currentEditMode },
                set: { [weak self] value in self?.viewModel.editMode = value ?? .inactive }
            )
        )
    }

    private func configureTitle() {
        guard let start = viewModel.verses.first, let end = viewModel.verses.last else {
            return
        }

        let title: MultipartText = "\(ayahRange: start ... end)"
        let label = UILabel()
        // Stops growing past the largest non-accessibility size, like the system's navigation titles, so
        // accessibility sizes don't truncate it to the sura name.
        label.attributedText = title.attributedString(ofSize: .body, maximumContentSizeCategory: .extraExtraExtraLarge)
        label.accessibilityLabel = title.accessibilityText
        navigationItem.titleView = label
    }

    private func presentNoteEditor(mode: NoteEditorMode) {
        let viewController = noteEditorBuilder.build(withListener: self, mode: mode)
        present(viewController, animated: true)
    }
}
