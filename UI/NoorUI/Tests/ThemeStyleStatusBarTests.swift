import UIKit
import XCTest
@testable import NoorUI

/// The reader's status bar showed dark content on dark pages and light content on light pages whenever the theme's
/// page appearance differed from the system's.
final class ThemeStyleStatusBarTests: XCTestCase {
    func test_lightPages_useDarkContent() {
        for style in [ThemeStyle.calm, .focus, .original, .paper] {
            XCTAssertEqual(style.statusBarStyle(compatibleWith: light), .darkContent, "\(style)")
        }
    }

    func test_darkPages_useLightContent() {
        for style in [ThemeStyle.calm, .focus, .original, .paper, .quiet] {
            XCTAssertEqual(style.statusBarStyle(compatibleWith: dark), .lightContent, "\(style)")
        }
    }

    // MARK: Private

    private let light = UITraitCollection(userInterfaceStyle: .light)
    private let dark = UITraitCollection(userInterfaceStyle: .dark)
}
