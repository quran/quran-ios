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
}
