//
//  ThemedColorInvert.swift
//  QuranEngine
//
//  Created by Mohamed Afifi on 2025-12-05.
//

import SwiftUI
import UIKit

private struct ThemedColorInvertModifier: ViewModifier {
    // MARK: Internal

    @Environment(\.quranPageColorScheme) var quranPageColorScheme
    @Environment(\.themeColors) var themeColors

    let flattensImage: Bool

    func body(content: Content) -> some View {
        let ink = QuranPageInk(themeColors: themeColors, quranPageColorScheme: quranPageColorScheme)
        if ink.isAsPrinted {
            flattened(content)
        } else if #available(iOS 17.0, *) {
            // One pass for both page schemes, see QuranPageInk.metal.
            content.colorEffect(
                ShaderLibrary.bundle(.module).quranPageInk(
                    .color(themeColors.text),
                    .float(ink.isDark ? 1 : 0)
                )
            )
        } else {
            // Rotating the hue back keeps colored chrome and tajweed colors meaningful, and the
            // multiply turns the white ink into the theme's text color.
            flattened(
                content
                    .colorInvert()
                    .hueRotation(.degrees(180))
                    .colorMultiply(themeColors.text)
            )
        }
    }

    // MARK: Private

    /// Without the shader, a full-resolution page image reaches Core Animation as is and blows the
    /// frame budget on page turns. `drawingGroup()` rasterizes it at screen size, as the shader does.
    @ViewBuilder
    private func flattened(_ view: some View) -> some View {
        if flattensImage {
            view.drawingGroup()
        } else {
            view
        }
    }
}

extension View {
    /// Colors Quran page ink with the theme's text color.
    public func invertThemedColorIfNeeded() -> some View {
        invertThemedColorIfNeeded(flattensImage: false)
    }

    /// Pass `true` for page and line images, so they render at screen size even when the ink shader is skipped.
    func invertThemedColorIfNeeded(flattensImage: Bool) -> some View {
        modifier(ThemedColorInvertModifier(flattensImage: flattensImage))
    }
}
