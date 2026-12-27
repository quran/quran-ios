//
//  AdvancedAudioOptionsViewController.swift
//  Quran
//

import Localization
import SwiftUI
import UIKit
import UIx
import VLogging

/// Hosts Audio Options and asks before closing it loses changes.
final class AdvancedAudioOptionsViewController: UIHostingController<AdvancedAudioOptionsView>, UIAdaptivePresentationControllerDelegate {
    // MARK: Lifecycle

    init(viewModel: AdvancedAudioOptionsViewModel) {
        self.viewModel = viewModel
        super.init(rootView: AdvancedAudioOptionsView(viewModel: viewModel))
        viewModel.confirmDiscard = { [weak self] in
            self?.confirmDiscard()
        }
    }

    @available(*, unavailable)
    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: Internal

    // ModalPresentationCoordinator, the presentation controller's delegate, forwards these two.

    func presentationControllerShouldDismiss(_ presentationController: UIPresentationController) -> Bool {
        !viewModel.hasChanges
    }

    func presentationControllerDidAttemptToDismiss(_ presentationController: UIPresentationController) {
        viewModel.close()
    }

    func makeDiscardConfirmation() -> UIAlertController {
        let alert = UIAlertController(
            title: l("notes.editor.discard.title"),
            message: nil,
            preferredStyle: .actionSheet
        )
        alert.addAction(UIAlertAction(title: l("notes.editor.discard.confirm"), style: .destructive) { [weak self] _ in
            self?.viewModel.dismiss()
        })
        alert.addAction(UIAlertAction(title: l("notes.editor.discard.keep-editing"), style: .cancel))
        if let popover = alert.popoverPresentationController {
            anchor(popover)
        }
        return alert
    }

    // MARK: Private

    private let viewModel: AdvancedAudioOptionsViewModel

    private func confirmDiscard() {
        // Closed again while the last question was still closing.
        if presentedViewController?.isBeingDismissed == true,
           afterPresentedTransition({ [weak self] in self?.viewModel.close() })
        {
            return
        }
        guard presentedViewController == nil else {
            return
        }
        logger.info("AudioOptions: confirm discarding changes")
        let alert = makeDiscardConfirmation()
        present(alert, animated: true) {
            // UIKit lets taps through to the bar the popover points at, so Play would work behind the question.
            alert.popoverPresentationController?.passthroughViews = nil
        }
    }

    /// Points at Close or, when a pushed screen shows Back instead, at the navigation bar's leading corner.
    private func anchor(_ popover: UIPopoverPresentationController) {
        guard let navigationController = findViewController(ofType: UINavigationController.self) else {
            popover.sourceView = view
            popover.sourceRect = view.bounds.leadingCorner(in: view)
            return
        }
        if let leadingItem = navigationController.topViewController?.navigationItem.firstLeadingItem {
            popover.barButtonItem = leadingItem
        } else {
            let navigationBar = navigationController.navigationBar
            popover.sourceView = navigationBar
            popover.sourceRect = navigationBar.bounds.inset(by: navigationBar.layoutMargins).leadingCorner(in: navigationBar)
        }
    }
}

private extension UINavigationItem {
    var firstLeadingItem: UIBarButtonItem? {
        // SwiftUI toolbars can fill the item groups instead of the left items.
        if #available(iOS 16.0, *), let item = leadingItemGroups.flatMap(\.barButtonItems).first {
            return item
        }
        return leftBarButtonItems?.first
    }
}

private extension CGRect {
    /// The size of a bar button in the top corner where `view`'s content starts.
    @MainActor
    func leadingCorner(in view: UIView) -> CGRect {
        let length: CGFloat = 44
        let isRightToLeft = view.effectiveUserInterfaceLayoutDirection == .rightToLeft
        return CGRect(x: isRightToLeft ? maxX - length : minX, y: minY, width: length, height: length)
    }
}
