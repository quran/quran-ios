//
//  AdaptiveQuranScrollViewTests.swift
//

import SwiftUI
import XCTest
@testable import NoorUI

@MainActor
final class AdaptiveQuranScrollViewTests: XCTestCase {
    /// On phones with a Home button the insets are the same from the first layout on, so nothing reports a change.
    func test_insetsThatNeverChange_leaveTheirRoomBesideTheContent() {
        var contentWidth: CGFloat = 0
        let view = AdaptiveQuranScrollView {
            Color.clear.frame(height: 20)
        } footer: {
            Color.clear.frame(height: 20)
        } content: { size in
            contentWidth = size.width
            return Color.clear.frame(width: size.width, height: size.height)
        }
        .environment(\.readableInsets, EdgeInsets(top: 32, leading: 8, bottom: 8, trailing: 12))

        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 375, height: 667))
        window.rootViewController = UIHostingController(rootView: view)
        window.makeKeyAndVisible()
        defer { window.isHidden = true }

        // Gives the measured sizes time to settle.
        let deadline = Date(timeIntervalSinceNow: 0.5)
        while Date() < deadline {
            window.layoutIfNeeded()
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.01))
        }
        XCTAssertEqual(contentWidth, 355, accuracy: 0.001)
    }
}
