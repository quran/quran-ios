//
//  ThemeStyleSelectorAccessibilityTests.swift
//

import AccessibilityTestSupport
import Localization
import SwiftUI
import XCTest
@testable import NoorUI

@MainActor
final class ThemeStyleSelectorAccessibilityTests: XCTestCase {
    func test_tiles_readOnlyTheThemeName() {
        let hosted = HostedAccessibilityElements(ThemeStyleSelector(selectedStyle: .constant(.calm)))
        defer { hosted.close() }

        XCTAssertEqual(
            Set(hosted.elements.map(\.accessibilityLabel)),
            [l("theme.style.paper"), l("theme.style.original"), l("theme.style.quiet"), l("theme.style.calm"), l("theme.style.focus")]
        )
    }

    func test_onlyTheSelectedTile_isReadAsSelected() {
        let hosted = HostedAccessibilityElements(ThemeStyleSelector(selectedStyle: .constant(.calm)))
        defer { hosted.close() }

        let selected = hosted.elements.filter { $0.accessibilityTraits.contains(.selected) }

        XCTAssertEqual(selected.map(\.accessibilityLabel), [l("theme.style.calm")])
    }
}
