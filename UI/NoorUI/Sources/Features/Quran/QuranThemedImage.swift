//
//  QuranThemedImage.swift
//  QuranEngine
//
//  Created by Mohamed Afifi on 2025-04-01.
//

import SwiftUI
import UIKit
import UIx

public struct QuranThemedImage: View {
    // MARK: Lifecycle

    public init(image: UIImage) {
        self.init(image: image, isAppActive: nil)
    }

    /// Tests pass `isAppActive` to stand in for the application's state.
    init(image: UIImage, isAppActive: Bool?) {
        self.image = image
        isAppActiveOverride = isAppActive
    }

    // MARK: Public

    public var body: some View {
        content
            .onSizeChange { newSize in
                // The size arrives again when the frozen image takes over, with nothing new to draw.
                let isFrozen = frozen != nil && newSize == size
                size = newSize
                // A page that shows up while the app isn't active, such as when audio turns the page behind
                // Control Center or on a locked phone, missed `willResignActive`.
                if !isFrozen, !isAppActive {
                    freeze(size: newSize)
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: UIApplication.willResignActiveNotification)) { _ in
                freeze(size: size)
            }
            .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in
                frozen = nil
            }
    }

    // MARK: Internal

    let image: UIImage

    /// Draws the themed image into a bitmap for one color scheme, without the GPU.
    static func render(
        _ image: UIImage,
        size: CGSize,
        scale: CGFloat,
        themeStyle: ThemeStyle,
        colorScheme: ColorScheme
    ) -> UIImage? {
        QuranPageInk(
            themeColors: ThemeColors(style: themeStyle, colorScheme: colorScheme),
            quranPageColorScheme: themeStyle.quranPageColorScheme(colorScheme)
        )
        .draw(image, size: size, scale: scale)
    }

    // MARK: Private

    /// The image as drawn for the time the app isn't active, for both color schemes.
    private struct FrozenImages {
        let light: UIImage
        let dark: UIImage

        func image(for colorScheme: ColorScheme) -> UIImage {
            colorScheme == .dark ? dark : light
        }
    }

    private let isAppActiveOverride: Bool?
    @State private var size: CGSize = .zero
    @State private var frozen: FrozenImages?
    @Environment(\.themeStyle) private var themeStyle
    @Environment(\.themeColorScheme) private var themeColorScheme
    @Environment(\.displayScale) private var displayScale

    private var isAppActive: Bool {
        isAppActiveOverride ?? (UIApplication.shared.applicationState == .active)
    }

    @ViewBuilder private var content: some View {
        if let frozen {
            Image(uiImage: frozen.image(for: themeColorScheme))
                .resizable()
                .aspectRatio(image.size, contentMode: .fit)
        } else {
            Self.themed(image)
        }
    }

    private static func themed(_ image: UIImage) -> some View {
        Image(uiImage: image)
            .resizable()
            .aspectRatio(contentMode: .fit)
            .invertThemedColorIfNeeded(flattensImage: true)
    }

    /// iOS denies a background app the GPU, yet redraws it for the app switcher snapshot after
    /// background launches and appearance changes. The ink shader and `drawingGroup()` then draw
    /// nothing, so the page ink vanishes from the snapshot. Draw the image into plain bitmaps for
    /// both color schemes and show them until the app is active again, as games stop rendering and
    /// keep their last frame. The bitmaps are drawn on the CPU, so a page can also freeze in the
    /// background.
    private func freeze(size: CGSize) {
        let render = { (colorScheme: ColorScheme) in
            Self.render(image, size: size, scale: displayScale, themeStyle: themeStyle, colorScheme: colorScheme)
        }
        guard let light = render(.light), let dark = render(.dark) else {
            return
        }
        frozen = FrozenImages(light: light, dark: dark)
    }
}
