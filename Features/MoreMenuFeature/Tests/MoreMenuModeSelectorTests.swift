//
//  MoreMenuModeSelectorTests.swift
//

import Localization
import SwiftUI
import UIKit
import XCTest
@testable import MoreMenuFeature

@MainActor
final class MoreMenuModeSelectorTests: XCTestCase {
    /// SwiftUI drops the picker's title, so the segmented control needs a named container.
    func test_segmentedControl_isInAContainerVoiceOverNames() throws {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        window.rootViewController = UIHostingController(rootView: MoreMenuModeSelector(mode: .constant(.arabic)))
        window.makeKeyAndVisible()
        defer { window.isHidden = true }
        window.layoutIfNeeded()

        let hostingView = try XCTUnwrap(window.rootViewController?.view)
        let container = try XCTUnwrap(hostingView.accessibilityElements?.first as? NSObject)

        XCTAssertEqual(container.accessibilityLabel, l("menu.mode"))
        XCTAssertTrue(container.accessibilityElements?.first is UISegmentedControl)
    }
}
