//
//  ModalPresentationCoordinatorTests.swift
//

import UIKit
import XCTest
@testable import UIx

@MainActor
final class ModalPresentationCoordinatorTests: XCTestCase {
    func test_shouldDismiss_isTrue_whenThePresentedViewControllerDoesNotDecide() {
        XCTAssertTrue(sut.presentationControllerShouldDismiss(makePresentationController(for: UIViewController())))
    }

    func test_shouldDismiss_isThePresentedViewControllersAnswer() {
        let presented = DecidingViewController()
        let presentationController = makePresentationController(for: presented)

        presented.allowsDismissal = false
        XCTAssertFalse(sut.presentationControllerShouldDismiss(presentationController))

        presented.allowsDismissal = true
        XCTAssertTrue(sut.presentationControllerShouldDismiss(presentationController))
    }

    func test_didAttemptToDismiss_tellsThePresentedViewController() {
        let presented = DecidingViewController()

        sut.presentationControllerDidAttemptToDismiss(makePresentationController(for: presented))

        XCTAssertEqual(presented.attemptsToDismiss, 1)
    }

    func test_dismiss_closesThePresentedViewControllerWithWhatItPresents() {
        // The coordinator is given a child, but UIKit presents from the root.
        presentSheetWithQuestion()

        sut.handle(.dismiss, from: child)

        XCTAssertEqual(root.dismissCount, 1)
        XCTAssertEqual(sheet.dismissCount, 0)
    }

    func test_dismiss_waitsForWhatThePresentedViewControllerPresentsToFinishItsTransition() {
        presentSheetWithQuestion()
        let transition = TransitionFake()
        question.transition = transition

        sut.handle(.dismiss, from: child)
        XCTAssertEqual(root.dismissCount, 0)

        question.transition = nil
        finish(transition)
        XCTAssertEqual(root.dismissCount, 1)
    }

    func test_dismiss_doesNothingAfterWaiting_whenAlreadyDismissedAnotherWay() {
        presentSheetWithQuestion()
        let transition = TransitionFake()
        question.transition = transition
        sut.handle(.dismiss, from: child)

        sut.presentationControllerDidDismiss(makePresentationController(for: sheet))
        question.transition = nil
        finish(transition)

        XCTAssertEqual(root.dismissCount, 0)
    }

    func test_dismiss_doesNotWait_withoutATransitionToWaitFor() {
        presentSheetWithQuestion()
        question.reportsClosing = true

        sut.handle(.dismiss, from: child)

        XCTAssertEqual(root.dismissCount, 1)
    }

    // MARK: Private

    private let sut = ModalPresentationCoordinator()
    private let root = TransitionlessViewController()
    private let child = TransitionlessViewController()
    private let sheet = TransitionlessViewController()
    private let question = TransitioningViewController()

    private func presentSheetWithQuestion() {
        root.addFullScreenChild(child)
        sut.handle(.present(sheet), from: child)
        sheet.present(question, animated: false)
    }

    /// Finishes `transition` and runs what waited for it, which runs on the main queue's next turn.
    private func finish(_ transition: TransitionFake) {
        transition.finish()
        let nextTurn = expectation(description: "main queue's next turn")
        DispatchQueue.main.async { nextTurn.fulfill() }
        wait(for: [nextTurn], timeout: 1)
    }

    private func makePresentationController(for presented: UIViewController) -> UIPresentationController {
        UIPresentationController(presentedViewController: presented, presenting: nil)
    }
}

/// Records presentations itself, since UIKit doesn't present from a sheet without a window scene.
/// Like UIKit, it presents from its parent when it has one. Dismissing is only counted.
private final class TransitionlessViewController: UIViewController {
    private(set) var dismissCount = 0
    private var presented: UIViewController?
    private weak var presenter: UIViewController?

    override var presentedViewController: UIViewController? { presented }
    override var presentingViewController: UIViewController? { presenter }

    override func present(_ viewController: UIViewController, animated _: Bool, completion: (() -> Void)? = nil) {
        let presenter = parent as? TransitionlessViewController ?? self
        presenter.presented = viewController
        (viewController as? TransitionlessViewController)?.presenter = presenter
        completion?()
    }

    override func dismiss(animated _: Bool, completion: (() -> Void)? = nil) {
        dismissCount += 1
        completion?()
    }
}

private final class DecidingViewController: UIViewController, UIAdaptivePresentationControllerDelegate {
    var allowsDismissal = true
    private(set) var attemptsToDismiss = 0

    func presentationControllerShouldDismiss(_ presentationController: UIPresentationController) -> Bool {
        allowsDismissal
    }

    func presentationControllerDidAttemptToDismiss(_ presentationController: UIPresentationController) {
        attemptsToDismiss += 1
    }
}

/// Reports that it's closing while `transition` is set.
private final class TransitioningViewController: UIViewController {
    var transition: TransitionFake?
    var reportsClosing = false

    override var isBeingDismissed: Bool { reportsClosing || transition != nil }
    override var transitionCoordinator: UIViewControllerTransitionCoordinator? { transition }
}

/// A transition that finishes when told to. Only its completions matter; the rest is what the protocol requires.
private final class TransitionFake: NSObject, UIViewControllerTransitionCoordinator {
    // MARK: Internal

    let isAnimated = true
    let presentationStyle = UIModalPresentationStyle.pageSheet
    let initiallyInteractive = false
    let isInterruptible = false
    let isInteractive = false
    let isCancelled = false
    let transitionDuration: TimeInterval = 0
    let percentComplete: CGFloat = 0
    let completionVelocity: CGFloat = 0
    let completionCurve = UIView.AnimationCurve.linear
    let containerView = UIView()
    let targetTransform = CGAffineTransform.identity

    func finish() {
        completions.forEach { $0(self) }
        completions = []
    }

    func animate(
        alongsideTransition animation: ((UIViewControllerTransitionCoordinatorContext) -> Void)?,
        completion: ((UIViewControllerTransitionCoordinatorContext) -> Void)?
    ) -> Bool {
        completions += [completion].compactMap { $0 }
        return true
    }

    func animateAlongsideTransition(
        in view: UIView?,
        animation: ((UIViewControllerTransitionCoordinatorContext) -> Void)?,
        completion: ((UIViewControllerTransitionCoordinatorContext) -> Void)?
    ) -> Bool {
        animate(alongsideTransition: animation, completion: completion)
    }

    func notifyWhenInteractionEnds(_ handler: @escaping (UIViewControllerTransitionCoordinatorContext) -> Void) {}
    func notifyWhenInteractionChanges(_ handler: @escaping (UIViewControllerTransitionCoordinatorContext) -> Void) {}
    func viewController(forKey key: UITransitionContextViewControllerKey) -> UIViewController? {
        nil
    }

    func view(forKey key: UITransitionContextViewKey) -> UIView? {
        nil
    }

    // MARK: Private

    private var completions: [(UIViewControllerTransitionCoordinatorContext) -> Void] = []
}
