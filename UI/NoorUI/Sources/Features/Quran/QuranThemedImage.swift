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
        self.init(image: image, isAppInactive: nil)
    }

    /// Tests pass `isAppInactive` to stand in for the application's state.
    init(image: UIImage, isAppInactive: Bool?) {
        self.image = image
        isAppInactiveOverride = isAppInactive
    }

    // MARK: Public

    public var body: some View {
        content
            .onSizeChange { newSize in
                // The size arrives again when the frozen image takes over, with nothing new to draw.
                let isFrozen = frozen != nil && newSize == size
                size = newSize
                // A page that audio turns to behind Control Center missed `willResignActive`. The GPU is still
                // available until the app is in the background.
                if !isFrozen, isAppInactive {
                    freeze()
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: UIApplication.willResignActiveNotification)) { _ in
                freeze()
            }
            .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in
                frozen = nil
            }
    }

    // MARK: Internal

    let image: UIImage

    /// Renders the themed image into a bitmap, ink shader included, for one color scheme.
    @available(iOS 16.0, *)
    @MainActor
    static func render(
        _ image: UIImage,
        size: CGSize,
        scale: CGFloat,
        themeStyle: ThemeStyle,
        colorScheme: ColorScheme
    ) -> UIImage? {
        let renderer = ImageRenderer(content: themed(image)
            .frame(width: size.width, height: size.height)
            .environment(\.themeStyle, themeStyle)
            .environment(\.colorScheme, colorScheme)
            .environment(\.themeColorSchemeOverride, colorScheme))
        renderer.scale = scale
        return renderer.uiImage
    }

    // MARK: Private

    /// The image as drawn while the app was last active, for both color schemes.
    private struct FrozenImages {
        let light: UIImage
        let dark: UIImage

        func image(for colorScheme: ColorScheme) -> UIImage {
            colorScheme == .dark ? dark : light
        }
    }

    private let isAppInactiveOverride: Bool?
    @State private var size: CGSize = .zero
    @State private var frozen: FrozenImages?
    @Environment(\.themeStyle) private var themeStyle
    @Environment(\.themeColorScheme) private var themeColorScheme
    @Environment(\.displayScale) private var displayScale

    private var isAppInactive: Bool {
        isAppInactiveOverride ?? (UIApplication.shared.applicationState == .inactive)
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
    /// nothing, so the page ink vanishes from the snapshot. While the GPU is still available,
    /// draw the image into plain bitmaps for both color schemes and show them until the app is
    /// active again, as games stop rendering and keep their last frame.
    private func freeze() {
        guard #available(iOS 16.0, *), size.width > 0, size.height > 0 else {
            return
        }
        let render = { (colorScheme: ColorScheme) in
            Self.render(image, size: size, scale: displayScale, themeStyle: themeStyle, colorScheme: colorScheme)
        }
        guard let light = render(.light), let dark = render(.dark) else {
            return
        }
        frozen = FrozenImages(light: light, dark: dark)
    }
}
