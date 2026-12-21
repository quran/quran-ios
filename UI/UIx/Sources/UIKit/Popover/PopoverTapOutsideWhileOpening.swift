//
//  PopoverTapOutsideWhileOpening.swift
//

import UIKit

/// Closes a popover tapped outside while it opens. UIKit ignores that tap until the popover is fully open, about a
/// second on iOS 26 as it morphs out of its source, though it honors a dismissal mid-opening. So this watches the
/// window while the popover opens and closes it the way UIKit's own tap outside does: asking its delegate first and
/// telling it once dismissed.
final class PopoverTapOutsideWhileOpening: UITapGestureRecognizer, UIGestureRecognizerDelegate {
    // MARK: Lifecycle

    private init(presented: UIViewController, presenting: UIViewController) {
        self.presented = presented
        self.presenting = presenting
        super.init(target: nil, action: nil)
        addTarget(self, action: #selector(tapped))
        cancelsTouchesInView = false
        delaysTouchesEnded = false
        delegate = self
    }

    // MARK: Internal

    /// Watches until `presented` finishes opening; call the returned closure then.
    static func watch(_ presented: UIViewController, presentedBy presenting: UIViewController) -> () -> Void {
        guard presented.isBeingPresented, let window = presenting.viewIfLoaded?.window else {
            return {}
        }
        let recognizer = PopoverTapOutsideWhileOpening(presented: presented, presenting: presenting)
        window.addGestureRecognizer(recognizer)
        return { [weak recognizer] in recognizer?.stop() }
    }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
        true
    }

    // MARK: Private

    private weak var presented: UIViewController?
    private weak var presenting: UIViewController?

    private func stop() {
        view?.removeGestureRecognizer(self)
    }

    @objc
    private func tapped() {
        guard let presented, presented.isBeingPresented, let presentationController = presented.presentationController else {
            stop()
            return
        }
        guard !presented.isModalInPresentation, !isInside(presented.view), !isOnPassthroughView(presentationController) else {
            return
        }
        stop()
        let delegate = presentationController.delegate
        if delegate?.presentationControllerShouldDismiss?(presentationController) == false {
            delegate?.presentationControllerDidAttemptToDismiss?(presentationController)
            return
        }
        delegate?.presentationControllerWillDismiss?(presentationController)
        (presenting ?? presented).dismiss(animated: true) {
            delegate?.presentationControllerDidDismiss?(presentationController)
        }
    }

    private func isInside(_ view: UIView?) -> Bool {
        guard let view else {
            return false
        }
        return view.bounds.contains(location(in: view))
    }

    private func isOnPassthroughView(_ presentationController: UIPresentationController) -> Bool {
        let passthroughViews = (presentationController as? UIPopoverPresentationController)?.passthroughViews ?? []
        return passthroughViews.contains { isInside($0) }
    }
}
