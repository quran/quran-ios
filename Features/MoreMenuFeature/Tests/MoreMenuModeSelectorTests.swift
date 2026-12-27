//
//  MoreMenuModeSelectorTests.swift
//

import AccessibilityTestSupport
import Localization
import SwiftUI
import UIKit
import XCTest
@testable import MoreMenuFeature

@MainActor
final class MoreMenuModeSelectorTests: XCTestCase {
    /// SwiftUI drops the picker's title, so the segmented control needs a named container.
    func test_segmentedControl_isInAContainerVoiceOverNames() throws {
        let hosted = HostedAccessibilityElements(MoreMenuModeSelector(mode: .constant(.arabic)))
        defer { hosted.close() }

        let hostingView = try XCTUnwrap(hosted.window.rootViewController?.view)
        let container = try XCTUnwrap(hostingView.accessibilityElements?.first as? NSObject)

        XCTAssertEqual(container.accessibilityLabel, l("menu.mode"))
        XCTAssertTrue(container.accessibilityElements?.first is UISegmentedControl)
    }
}
