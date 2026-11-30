//
//  MultipartTextFontCapTests.swift
//

import UIKit
import XCTest
@testable import NoorUI

final class MultipartTextFontCapTests: XCTestCase {
    /// The reader's title grew past its navigation bar at the largest text size.
    func test_cappingFontSizes_scalesEveryRunDownToTheMaximumSize() throws {
        let largest = font(.subheadline, .accessibilityExtraExtraExtraLarge)
        let text = NSMutableAttributedString(string: "Al-Kahf", attributes: [.font: largest])
        text.append(NSAttributedString(string: " glyph", attributes: [.font: largest.withSize(largest.pointSize * 1.2)]))

        let capped = MultipartText.cappingFontSizes(
            of: text,
            textStyle: .subheadline,
            currentPointSize: largest.pointSize,
            maximumContentSizeCategory: .extraExtraExtraLarge
        )

        let maximum = font(.subheadline, .extraExtraExtraLarge).pointSize
        let name = try XCTUnwrap(capped.attribute(.font, at: 0, effectiveRange: nil) as? UIFont)
        let glyph = try XCTUnwrap(capped.attribute(.font, at: text.length - 1, effectiveRange: nil) as? UIFont)
        XCTAssertEqual(name.pointSize, maximum, accuracy: 0.01)
        XCTAssertEqual(glyph.pointSize, maximum * 1.2, accuracy: 0.01)
        XCTAssertEqual(capped.string, text.string)
    }

    func test_cappingFontSizes_keepsSmallerSizes() {
        let large = font(.subheadline, .large)
        let text = NSAttributedString(string: "Al-Kahf", attributes: [.font: large])

        let capped = MultipartText.cappingFontSizes(
            of: text,
            textStyle: .subheadline,
            currentPointSize: large.pointSize,
            maximumContentSizeCategory: .extraExtraExtraLarge
        )

        XCTAssertEqual(capped, text)
    }

    // MARK: Private

    private func font(_ style: UIFont.TextStyle, _ category: UIContentSizeCategory) -> UIFont {
        UIFont.preferredFont(forTextStyle: style, compatibleWith: UITraitCollection(preferredContentSizeCategory: category))
    }
}
