//
//  HighlightColorPickerLayoutTests.swift
//

import CoreGraphics
import XCTest
@testable import NoorUI

final class HighlightColorPickerLayoutTests: XCTestCase {
    // Default (Large) metrics.
    private let circleLength: CGFloat = 36
    private let spacing: CGFloat = 8
    private let minimumTapLength: CGFloat = 44
    // "Remove" with its divider at Large.
    private let removeWidth: CGFloat = 72

    func test_wideRow_keepsRemoveInlineAtFullSize() {
        let layout = makeLayout(width: 400, removeWidth: removeWidth)

        XCTAssertTrue(layout.isRemoveInline)
        XCTAssertEqual(layout.slotWidth, 52)
        XCTAssertEqual(layout.circleLength, 36)
        XCTAssertEqual(layout.tapHeight, 44)
    }

    func test_iPhoneSERowAtLarge_keepsRemoveInlineWithFullTapAreas() {
        // An inset-grouped row on a 375 pt wide iPhone SE.
        let layout = makeLayout(width: 303, removeWidth: removeWidth)

        XCTAssertTrue(layout.isRemoveInline)
        XCTAssertGreaterThanOrEqual(layout.slotWidth, minimumTapLength)
        XCTAssertLessThanOrEqual(layout.slotWidth * 5 + removeWidth, 303)
        XCTAssertEqual(layout.circleLength, 36)
    }

    func test_longRemoveTitle_movesRemoveToItsOwnLineInsteadOfShrinkingTapAreas() {
        // "Entfernen" with its divider at Large on an iPhone SE row.
        let layout = makeLayout(width: 303, removeWidth: 105)

        XCTAssertFalse(layout.isRemoveInline)
        XCTAssertEqual(layout.slotWidth, 52)
        XCTAssertEqual(layout.circleLength, 36)
    }

    func test_accessibilitySize_stacksRemoveAndShrinksOnlyTheCircles() {
        // Metrics scaled for the largest accessibility size.
        let layout = HighlightColorPickerLayout(
            width: 303,
            colorCount: 5,
            removeWidth: 180,
            circleLength: 112,
            spacing: 25,
            minimumTapLength: minimumTapLength
        )

        XCTAssertFalse(layout.isRemoveInline)
        XCTAssertEqual(layout.slotWidth, 303 / 5, accuracy: 0.001)
        XCTAssertGreaterThanOrEqual(layout.slotWidth, minimumTapLength)
        XCTAssertEqual(layout.circleLength, 303 / 5 - 25, accuracy: 0.001)
        XCTAssertEqual(layout.tapHeight, minimumTapLength)
    }

    func test_noRemove_fitsTheColorsToTheWidth() {
        let layout = makeLayout(width: 200, removeWidth: nil)

        XCTAssertFalse(layout.isRemoveInline)
        XCTAssertEqual(layout.slotWidth, 40)
        XCTAssertEqual(layout.circleLength, 32)
    }

    private func makeLayout(width: CGFloat, removeWidth: CGFloat?) -> HighlightColorPickerLayout {
        HighlightColorPickerLayout(
            width: width,
            colorCount: 5,
            removeWidth: removeWidth,
            circleLength: circleLength,
            spacing: spacing,
            minimumTapLength: minimumTapLength
        )
    }
}
