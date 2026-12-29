//
//  TipCardTests.swift
//

import AccessibilityTestSupport
import SwiftUI
import XCTest
@testable import NoorUI

@MainActor
final class TipCardTests: XCTestCase {
    func test_link_isReadAfterTheAction_andEachRunsOnItsOwn() throws {
        let actionTaps = TapCounter()
        let linkTaps = TapCounter()
        let hosted = HostedAccessibilityElements(
            TipCard(
                title: "Your page bookmarks are here",
                text: "Each page is now its first ayah.",
                image: .book,
                action: TipCard.Action("Open") { actionTaps.count += 1 },
                link: TipCard.Action("What changed") { linkTaps.count += 1 },
                dismiss: {}
            )
        )
        defer { hosted.close() }

        let buttons = hosted.elements.filter { $0.accessibilityTraits.contains(.button) }
        let labels = buttons.map(\.accessibilityLabel)
        let action = try XCTUnwrap(labels.firstIndex(of: "Open"))
        let link = try XCTUnwrap(labels.firstIndex(of: "What changed"))
        XCTAssertLessThan(action, link)

        XCTAssertTrue(buttons[link].accessibilityActivate())
        XCTAssertEqual(linkTaps.count, 1)
        XCTAssertEqual(actionTaps.count, 0)
    }

    func test_withoutALink_hasNoSecondAction() {
        let hosted = HostedAccessibilityElements(
            TipCard(
                title: "Your page bookmarks are here",
                text: "Each page is now its first ayah.",
                image: .book,
                action: TipCard.Action("Open") {},
                dismiss: {}
            )
        )
        defer { hosted.close() }

        let buttons = hosted.elements.filter { $0.accessibilityTraits.contains(.button) }
        XCTAssertEqual(buttons.count, 2, "The action and the close button")
    }

    @MainActor
    private final class TapCounter {
        var count = 0
    }
}
