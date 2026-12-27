//
//  AyahNotesBuilder.swift
//

import AppDependencies
import NoorUI
import NoteEditorFeature
import QuranKit
import UIKit

@MainActor
public struct AyahNotesBuilder {
    // MARK: Lifecycle

    public init(container: AppDependencies) {
        self.container = container
    }

    // MARK: Public

    public func build(verses: [AyahNumber], presentsNewNote: Bool = false) -> UIViewController {
        let viewControllerReference = AyahNotesViewControllerReference()
        let viewModel = AyahNotesViewModel(
            verses: verses,
            noteService: container.mobileSyncNoteService()
        )
        let viewController = AyahNotesViewController(
            viewModel: viewModel,
            noteEditorBuilder: .init(container: container),
            presentsNewNote: presentsNewNote,
            addAction: { [viewControllerReference] in
                viewControllerReference.value?.addNote()
            },
            editAction: { [viewControllerReference] note in
                viewControllerReference.value?.editNote(note)
            }
        )
        viewControllerReference.value = viewController

        let navigationController = AyahNotesNavigationController(rootViewController: viewController)
        // iPhone keeps the page sheet, since a form sheet is also smaller on the unfolded iPhone Duo.
        navigationController.modalPresentationStyle = UIDevice.current.userInterfaceIdiom == .pad ? .formSheet : .pageSheet
        return navigationController
    }

    // MARK: Private

    private let container: AppDependencies
}

@MainActor
private final class AyahNotesViewControllerReference {
    weak var value: AyahNotesViewController?
}
