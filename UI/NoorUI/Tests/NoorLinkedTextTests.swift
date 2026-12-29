//
//  NoorLinkedTextTests.swift
//

import AccessibilityTestSupport
import SwiftUI
import XCTest
@testable import NoorUI

@MainActor
final class NoorLinkedTextTests: XCTestCase {
    func test_theWholeLine_isOneButtonThatRunsTheLink() throws {
        let taps = TapCounter()
        let hosted = HostedAccessibilityElements(
            NoorLinkedText("Each page is now its first ayah.", link: NoorTextLink("What changed") { taps.count += 1 })
        )
        defer { hosted.close() }

        let line = try XCTUnwrap(hosted.elements.first)
        XCTAssertEqual(hosted.elements.count, 1)
        XCTAssertEqual(line.accessibilityLabel, "Each page is now its first ayah. What changed")
        XCTAssertTrue(line.accessibilityTraits.contains(.button))

        XCTAssertTrue(line.accessibilityActivate())
        XCTAssertEqual(taps.count, 1)
    }

    @MainActor
    private final class TapCounter {
        var count = 0
    }
}
