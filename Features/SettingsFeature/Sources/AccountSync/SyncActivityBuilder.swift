//
//  SyncActivityBuilder.swift
//
//
//  Created by Mohamed Afifi on 2026-10-28.
//

import AnnotationsService
import AppDependencies
import HelpFeature
import Localization
import NoteEditorFeature
import ReadingService
import SwiftUI
import UIKit

@MainActor
struct SyncActivityBuilder {
    let container: AppDependencies

    /// - Parameter showsEveryHeldItem: Lists every held item, as the sign-out warning counts them, rather than the
    ///   shown ones.
    func build(navigationController: UINavigationController?, showsEveryHeldItem: Bool) -> UIViewController {
        let viewModel = SyncActivityViewModel(
            quranDataService: container.quranDataService,
            showsEveryHeldItem: showsEveryHeldItem,
            editor: heldItemEditor(navigationController: navigationController),
            openHelp: openHelp(navigationController: navigationController)
        )
        let viewController = UIHostingController(rootView: SyncActivityView(viewModel: viewModel))
        viewController.title = l("sync.activity.title")
        return viewController
    }

    /// Opens a help page over the screens of `navigationController`.
    func openHelp(navigationController: UINavigationController?) -> (HelpTopic) -> Void {
        { [container, weak navigationController] topic in
            guard let navigationController else {
                return
            }
            HelpBuilder(container: container).present(topic, from: navigationController)
        }
    }

    func heldItemEditor(navigationController: UINavigationController?) -> HeldItemEditor {
        HeldItemEditor(
            noteService: container.mobileSyncNoteService(),
            collectionService: container.ayahBookmarkCollectionService(),
            readingBookmarkService: container.readingBookmarkService(),
            readingPreferences: .shared,
            noteEditorBuilder: NoteEditorBuilder(container: container),
            navigationController: navigationController
        )
    }
}
