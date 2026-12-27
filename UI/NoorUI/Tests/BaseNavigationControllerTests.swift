import UIKit
import XCTest
@testable import NoorUI

@MainActor
final class BaseNavigationControllerTests: XCTestCase {
    func test_statusBarStyle_comesFromTopScreen() {
        let root = UIViewController()
        let top = UIViewController()
        let navigationController = BaseNavigationController(rootViewController: root)
        navigationController.pushViewController(top, animated: false)

        XCTAssertIdentical(navigationController.childForStatusBarStyle, top)
    }

    func test_verticalBar_staysAutomaticUnlessDisabled() throws {
        guard #available(iOS 27.1, *) else {
            throw XCTSkip("The vertical bar behavior needs iOS 27.1.")
        }
        let navigationController = BaseNavigationController(rootViewController: UIViewController())
        XCTAssertEqual(navigationController.preferredVerticalBarBehavior, .automatic)

        navigationController.disablesVerticalBar = true

        XCTAssertEqual(navigationController.preferredVerticalBarBehavior, .disabled)
        XCTAssertNil(navigationController.childForPreferredVerticalBarBehavior)
    }
}
