//
//  HelpPageColors.swift
//

import UIKit

/// The colors of the help pages that the screen around them has to match.
enum HelpPageColors {
    /// The background of a help page in light and in dark, as 0xRRGGBB. They are `--bg` in
    /// `Help/src/styles.css`, and a test keeps them the same.
    static let lightBackground = 0xFAFAFA
    static let darkBackground = 0x000000

    /// The background of a help page, for the screen behind the web view. It shows before the first page has
    /// drawn, and where a page is pulled past its top or bottom. With the system's own background there, the
    /// screen was white around a light gray page, and dark gray around a black one.
    ///
    /// The app cannot ask WebKit for the page's color instead: a web view that is not opaque reports a clear
    /// `underPageBackgroundColor`, whatever the page's background is.
    static let background = UIColor { traits in
        color(traits.userInterfaceStyle == .dark ? darkBackground : lightBackground)
    }

    private static func color(_ rgb: Int) -> UIColor {
        UIColor(
            red: CGFloat((rgb >> 16) & 0xFF) / 255,
            green: CGFloat((rgb >> 8) & 0xFF) / 255,
            blue: CGFloat(rgb & 0xFF) / 255,
            alpha: 1
        )
    }
}
