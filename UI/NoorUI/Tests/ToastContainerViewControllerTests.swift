import UIKit
import XCTest
@testable import NoorUI

@MainActor
final class ToastContainerViewControllerTests: XCTestCase {
    func testAppRootSetsTheStatusBarAndHomeIndicator() {
        let root = UIViewController()

        XCTAssertIdentical(appScreen(root: root), root)
    }

    func testFullScreenPresentedScreenTakesThemOver() {
        let fullScreen = UIViewController()
        fullScreen.modalPresentationStyle = .fullScreen

        XCTAssertIdentical(appScreen(root: UIViewController(), presenting: fullScreen), fullScreen)
    }

    func testSheetLeavesThemToTheScreenUnderIt() {
        let root = UIViewController()

        XCTAssertIdentical(appScreen(root: root, presenting: UIViewController()), root)
    }

    func testSheetThatCapturesTheStatusBarTakesThemOver() {
        let sheet = UIViewController()
        sheet.modalPresentationCapturesStatusBarAppearance = true

        XCTAssertIdentical(appScreen(root: UIViewController(), presenting: sheet), sheet)
    }

    func testToastIsLimitedAndCenteredInWideWindow() {
        let (container, toast) = show(Toast("Bookmark removed"), windowWidth: 1024)

        XCTAssertEqual(toast.frame.width, 500 + 2 * horizontalPadding, accuracy: 0.5)
        XCTAssertEqual(toast.frame.midX, container.bounds.midX, accuracy: 0.5)
    }

    func testTouchesBesideToastPassThroughInWideWindow() {
        let (container, toast) = show(Toast("Bookmark removed"), windowWidth: 1024)

        XCTAssertNotNil(container.hitTest(toast.center, with: nil))
        XCTAssertNil(container.hitTest(CGPoint(x: 100, y: toast.center.y), with: nil))
        XCTAssertNil(container.hitTest(CGPoint(x: 924, y: toast.center.y), with: nil))
    }

    func testToastFillsNarrowWindow() {
        let (container, toast) = show(Toast("Bookmark removed"), windowWidth: 402)

        XCTAssertEqual(toast.frame.minX, 0, accuracy: 0.5)
        XCTAssertEqual(toast.frame.width, container.bounds.width, accuracy: 0.5)
    }

    func testToastWidensWithItsWindow() {
        let (container, toast) = show(Toast("Bookmark removed"), windowWidth: 402)

        container.window?.frame.size.width = 1024
        container.layoutIfNeeded()

        XCTAssertEqual(toast.frame.width, 500 + 2 * horizontalPadding, accuracy: 0.5)
        XCTAssertEqual(toast.frame.midX, container.bounds.midX, accuracy: 0.5)
    }

    func testToastIsAsTallAsItsContentAfterItsWindowWidens() {
        let toast = Toast(
            "Note saved",
            subtitle: "Sign in to see your notes, bookmarks and collections on Quran.com and on all of your other devices.",
            action: ToastAction(title: "Undo", handler: {})
        )
        let (container, toastView) = show(toast, windowWidth: 402)
        let narrowHeight = toastView.frame.height
        XCTAssertEqual(narrowHeight, fittingHeight(toastView), accuracy: 0.5)

        container.window?.frame.size.width = 1024
        container.layoutIfNeeded()

        XCTAssertLessThan(toastView.frame.height, narrowHeight)
        XCTAssertEqual(toastView.frame.height, fittingHeight(toastView), accuracy: 0.5)
    }

    func testToastIsFirstPlacedAtItsFinalWidthInLandscape() {
        let (container, toast) = show(Toast("Bookmark removed"), windowWidth: 874, sideSafeArea: 62)

        XCTAssertEqual(try XCTUnwrap(placedWidths.first), 500 + 2 * horizontalPadding, accuracy: 0.5)
        XCTAssertEqual(toast.frame.width, 500 + 2 * horizontalPadding, accuracy: 0.5)
        XCTAssertEqual(toast.frame.midX, container.bounds.midX, accuracy: 0.5)
    }

    // MARK: Private

    /// SwiftUI's default padding, on each side of the card inside the toast's view.
    private let horizontalPadding: CGFloat = 16
    /// The widths the shown toast was placed at, in order.
    private var placedWidths: [CGFloat] = []

    private func fittingHeight(_ toast: UIView) -> CGFloat {
        toast.sizeThatFits(CGSize(width: toast.frame.width, height: .greatestFiniteMagnitude)).height
    }

    /// Shows `toast` at the default text size and returns the container's view and the toast's.
    private func show(_ toast: Toast, windowWidth: CGFloat, sideSafeArea: CGFloat = 0) -> (container: UIView, toast: UIView) {
        let toastViewController = ToastHostingController(
            toast: toast,
            dismiss: {},
            userDismiss: {},
            voiceOverFocusChange: { _ in }
        )
        let container = ToastContainerViewController(
            toastViewController: toastViewController,
            bottomOffset: toast.bottomOffset,
            placement: { [weak self] _, toastWidth in
                self?.placedWidths.append(toastWidth)
                return toast.bottomOffset
            },
            userDismiss: {}
        )
        container.additionalSafeAreaInsets = UIEdgeInsets(top: 0, left: sideSafeArea, bottom: 0, right: sideSafeArea)
        container.setOverrideTraitCollection(
            UITraitCollection(preferredContentSizeCategory: .large),
            forChild: toastViewController
        )
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: windowWidth, height: 874))
        window.rootViewController = container
        window.isHidden = false
        addTeardownBlock { window.isHidden = true }
        container.showToast()
        container.view.layoutIfNeeded()
        return (container.view, toastViewController.view)
    }

    /// Shows `root` in a window, presents `screen` over it, and reads the screen the toast defers to.
    private func appScreen(root: UIViewController, presenting screen: UIViewController? = nil) -> UIViewController? {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 402, height: 874))
        window.rootViewController = root
        window.isHidden = false
        addTeardownBlock { window.isHidden = true }
        if let screen {
            root.present(screen, animated: false)
            XCTAssertIdentical(root.presentedViewController, screen)
        }
        return ToastContainerViewController.appScreen(in: [window])
    }
}
