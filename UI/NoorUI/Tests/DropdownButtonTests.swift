//
//  DropdownButtonTests.swift
//

import AccessibilityTestSupport
import SwiftUI
import UIKit
import XCTest
@testable import NoorUI

@MainActor
final class DropdownButtonTests: XCTestCase {
    // MARK: Internal

    func test_voiceOver_readsTheTitleAndTheSelectedItem() {
        let hosted = HostedAccessibilityElements(makeButton())
        defer { hosted.close() }

        XCTAssertEqual(hosted.elements.map(\.accessibilityLabel), ["Appearance"])
        XCTAssertEqual(hosted.elements.map(\.accessibilityValue), ["Dark"])
    }

    func test_voiceControl_matchesTheItemOnScreenThenTheTitle() {
        let hosted = HostedAccessibilityElements(makeButton())
        defer { hosted.close() }

        XCTAssertEqual(hosted.elements.map(\.accessibilityUserInputLabels), [["Dark", "Appearance"]])
    }

    func test_touchTarget_is44PointsHighWithoutGrowingTheRow() throws {
        let button = makeButton().dynamicTypeSize(.large)
        let rowHeight = UIHostingController(rootView: button).sizeThatFits(in: CGSize(width: 390, height: 844)).height
        let hosted = HostedAccessibilityElements(button)
        defer { hosted.close() }

        let frame = try XCTUnwrap(hosted.elements.first).accessibilityFrame

        XCTAssertLessThan(rowHeight, 44)
        XCTAssertEqual(frame.height, 44, accuracy: 0.5)
        for y in [frame.minY + 1, frame.maxY - 1] {
            XCTAssertTrue(hosted.window.hitTest(CGPoint(x: frame.midX, y: y), with: nil) is UIButton, "\(y) in \(frame)")
        }
    }

    // MARK: Private

    private func makeButton() -> some View {
        DropdownButton(title: "Appearance", items: ["Light", "Dark"], selectedItem: .constant("Dark"), value: "Dark") {
            Text($0)
        }
    }
}
