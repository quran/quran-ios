//
//  UIViewController+MidTransitionPresentation.swift
//

import UIKit

public extension UIViewController {
    /// Whether presenting `viewController` now would start while the presented view controller is still opening,
    /// which UIKit refuses. Check this before presenting and drop the presentation instead, as
    /// `presentPopover(_:pointingTo:)`, NoorUI's `BaseViewController` and `ModalPresentationCoordinator` do.
    func presentationWouldStartMidTransition(_ viewController: UIViewController) -> Bool {
        guard let presentedViewController, presentedViewController !== viewController else {
            return false
        }
        return presentedViewController.isBeingPresented
    }

    /// Whether the presented view controller is still opening or closing, when UIKit drops another presentation.
    var isPresentedViewControllerInTransition: Bool {
        guard let presentedViewController else {
            return false
        }
        return presentedViewController.isBeingPresented || presentedViewController.isBeingDismissed
    }

    /// Runs `action` once the presented view controller finishes opening or closing. Returns false, without running
    /// it, when there is no transition to wait for.
    func afterPresentedTransition(_ action: @escaping () -> Void) -> Bool {
        let coordinator = presentedViewController?.transitionCoordinator ?? transitionCoordinator
        return coordinator?.animate(alongsideTransition: nil) { _ in
            // UIKit may still report the transition inside its completion.
            DispatchQueue.main.async(execute: action)
        } ?? false
    }

    /// Closes the presented view controller, or this one when it is the presented one, so that `completion` can
    /// present another in its place.
    ///
    /// A popover closes at once instead of morphing back into its source. On iOS 26 UIKit reports that morph done
    /// about a second after it looks done and holds any presentation until then, while taps still land. A
    /// presentation started in that window can leave the next sheet unable to close.
    func dismissToPresent(completion: @escaping () -> Void) {
        let dismissed = presentedViewController ?? outermostParent
        dismiss(animated: dismissed.modalPresentationStyle != .popover, completion: completion)
    }

    /// The container that was presented, when this is a child of it.
    private var outermostParent: UIViewController {
        var viewController = self
        while let parent = viewController.parent {
            viewController = parent
        }
        return viewController
    }
}
