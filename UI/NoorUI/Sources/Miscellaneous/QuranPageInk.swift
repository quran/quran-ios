//
//  QuranPageInk.swift
//  QuranEngine
//

import SwiftUI
import UIKit

/// How a theme colors the ink of Quran page images.
///
/// `ThemedColorInvertModifier` draws it on the GPU, and `draw(_:size:scale:)` draws the same on the CPU, for when
/// the app has no GPU.
struct QuranPageInk {
    // MARK: Lifecycle

    init(themeColors: ThemeColors, quranPageColorScheme: ColorScheme) {
        isDark = quranPageColorScheme == .dark
        let color = themeColors.style.textColor.resolvedColor(with: themeColors.colorScheme.traitCollection)
        var red: CGFloat = 0
        var green: CGFloat = 0
        var blue: CGFloat = 0
        var alpha: CGFloat = 0
        color.getRed(&red, green: &green, blue: &blue, alpha: &alpha)
        text = SIMD3(Float(red), Float(green), Float(blue))
    }

    // MARK: Internal

    let isDark: Bool

    /// Whether the image shows as printed. Original light pages skip the shader, whose black point would still
    /// darken gray ink, and light pages keep black ink before iOS 17.
    var isAsPrinted: Bool {
        if isDark {
            return false
        }
        if #available(iOS 17.0, *) {
            return text.max() < 0.5 / 255
        }
        return true
    }

    /// Draws `image` with this ink into a bitmap of `size` points, without the GPU.
    func draw(_ image: UIImage, size: CGSize, scale: CGFloat) -> UIImage? {
        let width = Int((size.width * scale).rounded())
        let height = Int((size.height * scale).rounded())
        guard width > 0, height > 0,
              let colorSpace = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(
                  data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                  space: colorSpace, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
              )
        else {
            return nil
        }

        // UIKit draws from the top left.
        context.translateBy(x: 0, y: CGFloat(height))
        context.scaleBy(x: 1, y: -1)
        context.interpolationQuality = .high
        UIGraphicsPushContext(context)
        image.draw(in: CGRect(x: 0, y: 0, width: width, height: height))
        UIGraphicsPopContext()

        if !isAsPrinted, let data = context.data {
            color(UnsafeMutableRawBufferPointer(start: data, count: width * height * 4))
        }
        return context.makeImage().map { UIImage(cgImage: $0, scale: scale, orientation: .up) }
    }

    // MARK: Private

    /// The theme's text color, in sRGB.
    private let text: SIMD3<Float>

    /// Colors premultiplied RGBA pixels in place.
    private func color(_ pixels: UnsafeMutableRawBufferPointer) {
        for index in stride(from: 0, to: pixels.count, by: 4) where pixels[index + 3] > 0 {
            let alpha = Float(pixels[index + 3])
            let red = pixels[index]
            let green = pixels[index + 1]
            let blue = pixels[index + 2]
            // Most ink is black, which always becomes the text color.
            let ink = red | green | blue == 0 ? text : ink(SIMD3(Float(red), Float(green), Float(blue)) / alpha)
            let color = (ink.clamped(lowerBound: .zero, upperBound: .one) * alpha).rounded(.toNearestOrAwayFromZero)
            pixels[index] = UInt8(color.x)
            pixels[index + 1] = UInt8(color.y)
            pixels[index + 2] = UInt8(color.z)
        }
    }

    /// The same as `quranPageInk` in QuranPageInk.metal, which explains it. Keep them in step.
    private func ink(_ color: SIMD3<Float>) -> SIMD3<Float> {
        if isDark {
            let luma = (color * SIMD3(0.213, 0.715, 0.072)).sum()
            return text * (color + (1 - 2 * luma))
        }
        let blackPoint: Float = 0.16
        let chroma = color.max() - color.min()
        let edge = min(max((chroma - 0.02) / (0.15 - 0.02), 0), 1)
        let neutral = 1 - edge * edge * (3 - 2 * edge)
        let level = ((color - blackPoint) / (1 - blackPoint)).clamped(lowerBound: .zero, upperBound: .one)
        let leveled = level + text * (SIMD3.one - level)
        return color + (leveled - color) * neutral
    }
}
