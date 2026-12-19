//
//  UIViewController+MidTransitionPresentation.swift
//

import ObjectiveC
import UIKit

/// On iOS 26 a popover morphs open and closed for about a second while the screen stays interactive, so taps land
/// mid-transition. Tested on iOS 26.5 and 27.2, UIKit takes most of them: it dismisses a popover that is still
/// opening, and presents over one that is still closing. What it can't take is a presentation that starts while a
/// dismissal is on its way to another presentation, like the More menu closing to open the Translations sheet: that
/// sheet then keeps `isBeingDismissed` stuck and ignores every dismiss.
public extension UIViewController {
    /// Whether presenting `viewController` now would start mid-transition in a way UIKit can't take: while the
    /// presented view controller is still opening, or while it closes on its way to another presentation. Check this
    /// before presenting and drop the presentation instead, as `presentPopover(_:pointingTo:)`, NoorUI's
    /// `BaseViewController` and `ModalPresentationCoordinator` do.
    func presentationWouldStartMidTransition(_ viewController: UIViewController) -> Bool {
        guard let presentedViewController, presentedViewController !== viewController else {
            return false
        }
        if presentedViewController.isBeingPresented {
            return true
        }
        return presentedViewController.isBeingDismissed && presentedViewController.dismissalLeadsToPresentation
    }

    /// Dismisses like `dismiss(animated:completion:)` when `completion` presents something else, keeping other
    /// presentations out until the dismissal ends.
    func dismissBeforePresenting(animated: Bool = true, completion: @escaping () -> Void) {
        let dismissed = presentedViewController ?? outermostParent
        dismissed.dismissalLeadsToPresentation = true
        dismiss(animated: animated) { [weak dismissed] in
            dismissed?.dismissalLeadsToPresentation = false
            completion()
        }
    }

    /// The container that was presented, when this is a child of it.
    private var outermostParent: UIViewController {
        var viewController = self
        while let parent = viewController.parent {
            viewController = parent
        }
        return viewController
    }

    private var dismissalLeadsToPresentation: Bool {
        get { objc_getAssociatedObject(self, &dismissalLeadsToPresentationKey) as? Bool ?? false }
        set { objc_setAssociatedObject(self, &dismissalLeadsToPresentationKey, newValue, .OBJC_ASSOCIATION_RETAIN_NONATOMIC) }
    }
}

@MainActor private var dismissalLeadsToPresentationKey: UInt8 = 0
