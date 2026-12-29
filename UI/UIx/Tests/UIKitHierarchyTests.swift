import UIKit
import XCTest
@testable import UIx

@MainActor
final class UIKitHierarchyTests: XCTestCase {
    func test_nearestViewControllerWalksUpResponderChain() {
        let viewController = UIViewController()
        let containerView = UIView()
        let nestedView = UIView()
        viewController.view.addSubview(containerView)
        containerView.addSubview(nestedView)

        XCTAssertIdentical(nestedView.nearestViewController, viewController)
    }

    func test_findViewControllerSearchesContainedViewControllers() {
        let rootViewController = UIViewController()
        let containerViewController = UIViewController()
        let splitViewController = UISplitViewController()
        rootViewController.addChild(containerViewController)
        containerViewController.addChild(splitViewController)

        XCTAssertIdentical(
            rootViewController.findViewController(ofType: UISplitViewController.self),
            splitViewController
        )
    }

    func test_mostVisibleSubviewReturnsSubviewWithLargestVisibleArea() {
        let rootView = UIView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
        let mostlyOffscreenScrollView = UIScrollView(frame: CGRect(x: -90, y: 0, width: 100, height: 100))
        let visibleScrollView = UIScrollView(frame: CGRect(x: 10, y: 0, width: 80, height: 100))
        rootView.addSubview(mostlyOffscreenScrollView)
        rootView.addSubview(visibleScrollView)

        XCTAssertIdentical(
            rootView.mostVisibleSubview(ofType: UIScrollView.self),
            visibleScrollView
        )
    }
}
