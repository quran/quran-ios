import SwiftUI
import XCTest
@testable import UIx

@MainActor
final class PreferredContentSizeMatchesScrollViewTests: XCTestCase {
    func test_preferredHeight_followsContentThatGrowsAndShrinks() {
        let controller = AutoUpdatingPreferredContentSizeHostingController(rootView: content(height: 200))
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 320, height: 600))
        window.rootViewController = controller
        window.makeKeyAndVisible()
        defer { window.isHidden = true }

        assertPreferredHeight(of: controller, becomes: 200)
        controller.rootView = content(height: 300)
        assertPreferredHeight(of: controller, becomes: 300)
        controller.rootView = content(height: 120)
        assertPreferredHeight(of: controller, becomes: 120)
    }

    private func content(height: CGFloat) -> some View {
        PreferredContentSizeMatchesScrollView {
            ScrollView {
                Color.clear.frame(height: height)
            }
        }
    }

    private func assertPreferredHeight(
        of controller: UIViewController,
        becomes height: CGFloat,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        let deadline = Date(timeIntervalSinceNow: 2)
        while abs(controller.preferredContentSize.height - height) > 0.5, Date() < deadline {
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.02))
        }
        XCTAssertEqual(controller.preferredContentSize.height, height, accuracy: 0.5, file: file, line: line)
    }
}
