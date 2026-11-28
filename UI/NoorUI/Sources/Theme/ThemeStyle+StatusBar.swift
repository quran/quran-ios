//
//  ThemeStyle+StatusBar.swift
//  QuranEngine
//

import UIKit

extension ThemeStyle {
    /// The status bar content that reads on the theme's background in `traitCollection`: dark on a light page,
    /// light on a dark one. The background decides, not the system appearance, which the theme can override.
    public func statusBarStyle(compatibleWith traitCollection: UITraitCollection) -> UIStatusBarStyle {
        let background = backgroundColor.resolvedColor(with: traitCollection)
        // Black and white text contrast equally with a background of this relative luminance.
        return background.relativeLuminance > 0.179 ? .darkContent : .lightContent
    }
}
