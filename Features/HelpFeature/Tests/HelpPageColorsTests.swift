//
//  HelpPageColorsTests.swift
//

import UIKit
import XCTest
@testable import HelpFeature

final class HelpPageColorsTests: XCTestCase {
    /// The screen behind a help page is the page's own color, or a pull past the page's edge shows a second color.
    func test_background_isTheHelpPagesOwn() throws {
        let styles = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // Tests
            .deletingLastPathComponent() // HelpFeature
            .deletingLastPathComponent() // Features
            .deletingLastPathComponent() // The repository
            .appendingPathComponent("Help/src/styles.css")
        let css = try String(contentsOf: styles, encoding: .utf8)
        // The first --bg is the light one; the dark one follows, once for the device's setting and once for
        // the reader's own choice.
        let pattern = try NSRegularExpression(pattern: "--bg:#([0-9a-fA-F]{6})")
        let backgrounds = pattern.matches(in: css, range: NSRange(css.startIndex..., in: css)).map { match in
            Int((css as NSString).substring(with: match.range(at: 1)), radix: 16)
        }

        XCTAssertEqual(backgrounds.first, HelpPageColors.lightBackground)
        XCTAssertEqual(Set(backgrounds.dropFirst()), [HelpPageColors.darkBackground])
    }

    func test_background_followsLightAndDark() {
        let light = HelpPageColors.background.resolvedColor(with: UITraitCollection(userInterfaceStyle: .light))
        let dark = HelpPageColors.background.resolvedColor(with: UITraitCollection(userInterfaceStyle: .dark))

        XCTAssertEqual(light.rgb, HelpPageColors.lightBackground)
        XCTAssertEqual(dark.rgb, HelpPageColors.darkBackground)
    }
}

private extension UIColor {
    var rgb: Int {
        var red: CGFloat = 0
        var green: CGFloat = 0
        var blue: CGFloat = 0
        getRed(&red, green: &green, blue: &blue, alpha: nil)
        return Int((red * 255).rounded()) << 16 | Int((green * 255).rounded()) << 8 | Int((blue * 255).rounded())
    }
}
