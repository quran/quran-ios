//
//  ThemeColors.swift
//  QuranEngine
//

import SwiftUI
import UIKit

/// Theme colors resolved for SwiftUI.
///
/// Read them with `@Environment(\.themeColors)` instead of wrapping `ThemeStyle`'s `UIColor`s,
/// so they honor `themeColorScheme`. UIKit code keeps using `ThemeStyle`'s `UIColor`s.
public struct ThemeColors: Equatable {
    // MARK: Public

    public var background: Color { resolve(style.backgroundColor) }
    public var text: Color { resolve(style.textColor) }
    public var secondaryText: Color { resolve(style.secondaryTextColor) }
    public var secondaryBackground: Color { resolve(style.secondaryBackgroundColor) }
    public var pageSeparatorBackground: Color { resolve(style.pageSeparatorBackground) }
    public var pageSeparatorLine: Color { resolve(style.pageSeparatorLine) }

    // MARK: Internal

    let style: ThemeStyle
    let colorScheme: ColorScheme

    // MARK: Private

    private func resolve(_ color: UIColor) -> Color {
        Color(color.resolvedColor(with: colorScheme.traitCollection))
    }
}

private struct ThemeColorSchemeOverrideKey: EnvironmentKey {
    static let defaultValue: ColorScheme? = nil
}

extension EnvironmentValues {
    /// Color scheme for theme-colored content. Defaults to the view's color scheme.
    public var themeColorScheme: ColorScheme {
        themeColorSchemeOverride ?? colorScheme
    }

    /// Quran pages are dark in the quiet theme whatever the appearance mode, so their images and
    /// chrome follow this instead of `themeColorScheme`.
    public var quranPageColorScheme: ColorScheme {
        themeStyle.quranPageColorScheme(themeColorScheme)
    }

    public var themeColors: ThemeColors {
        ThemeColors(style: themeStyle, colorScheme: themeColorScheme)
    }

    var themeColorSchemeOverride: ColorScheme? {
        get { self[ThemeColorSchemeOverrideKey.self] }
        set { self[ThemeColorSchemeOverrideKey.self] = newValue }
    }
}

extension ThemeStyle {
    /// See `EnvironmentValues.quranPageColorScheme`.
    func quranPageColorScheme(_ colorScheme: ColorScheme) -> ColorScheme {
        self == .quiet ? .dark : colorScheme
    }
}

extension ColorScheme {
    var traitCollection: UITraitCollection {
        switch self {
        case .light: return UITraitCollection(userInterfaceStyle: .light)
        case .dark: return UITraitCollection(userInterfaceStyle: .dark)
        @unknown default: return UITraitCollection(userInterfaceStyle: .light)
        }
    }
}
