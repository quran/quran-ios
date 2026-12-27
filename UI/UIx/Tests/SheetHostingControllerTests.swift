import SwiftUI
import UIKit
import XCTest
@testable import UIx

@MainActor
final class SheetHostingControllerTests: XCTestCase {
    func test_appearing_clearsTheBackgroundOnlyWhereSheetsAreGlass() {
        let sut = SheetHostingController(rootView: Color.clear)

        showInWindow(sut)

        if #available(iOS 26.0, *) {
            XCTAssertNil(sut.view.backgroundColor)
        } else {
            XCTAssertEqual(sut.view.backgroundColor, .systemBackground)
        }
    }

    private func showInWindow(_ viewController: UIViewController) {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        window.rootViewController = viewController
        window.makeKeyAndVisible()
        window.layoutIfNeeded()
        addTeardownBlock { @MainActor in
            window.isHidden = true
        }
    }
}
