//
//  ThemedColorInvertTests.swift
//

import SwiftUI
import UIKit
import XCTest
@testable import NoorUI

@MainActor
final class ThemedColorInvertTests: XCTestCase {
    func test_originalLightPage_keepsBlackInk() throws {
        guard #available(iOS 16.0, *) else { throw XCTSkip("ImageRenderer needs iOS 16") }
        let ink = try rendered(.black, .original, colorScheme: .light)
        assertEqual(ink, pixel(of: .black))
    }

    func test_originalLightPage_keepsGrayInkAndColors() throws {
        guard #available(iOS 16.0, *) else { throw XCTSkip("ImageRenderer needs iOS 16") }
        // Original light pages skip the shader, so gray ink and colors stay as printed.
        for color in [UIColor(sRGB: 0x1C2127), UIColor(sRGB: 0x04943C), UIColor(sRGB: 0xE01020)] {
            let rendered = try rendered(color, .original, colorScheme: .light)
            assertEqual(rendered, pixel(of: color))
        }
    }

    func test_quietPage_tintsInkWithTheAppearanceTextColor() throws {
        guard #available(iOS 16.0, *) else { throw XCTSkip("ImageRenderer needs iOS 16") }
        for scheme in [ColorScheme.light, .dark] {
            let ink = try rendered(.black, .quiet, colorScheme: .dark, themeColorScheme: scheme)
            assertEqual(ink, pixel(of: textColor(.quiet, scheme)), "\(scheme)")
        }
    }

    func test_calmLightPage_tintsBlackInkAndKeepsColors() throws {
        guard #available(iOS 17.0, *) else { throw XCTSkip("Light pages are tinted from iOS 17") }
        let text = pixel(of: textColor(.calm, .light))
        let ink = try rendered(.black, .calm, colorScheme: .light)
        assertEqual(ink, text)

        // The 1440 Mushaf prints dark gray ink.
        let grayInk = try rendered(UIColor(sRGB: 0x1C2127), .calm, colorScheme: .light)
        assertEqual(grayInk, text)

        let green = UIColor(sRGB: 0x04943C)
        let color = try rendered(green, .calm, colorScheme: .light)
        assertEqual(color, pixel(of: green))
    }

    func test_darkPage_keepsHueOfColors() throws {
        guard #available(iOS 17.0, *) else { throw XCTSkip("The ink shader needs iOS 17") }
        // Inverting #04943C and rotating its hue back gives #25B55D, which the text color multiplies.
        let text = textColor(.calm, .dark)
        let color = try rendered(UIColor(sRGB: 0x04943C), .calm, colorScheme: .dark)
        assertEqual(color, pixel(of: UIColor(sRGB: 0x25B55D).multiplied(by: text)))
    }

    func test_darkPage_clampsBrightColorsAfterTheTextColor() throws {
        guard #available(iOS 17.0, *) else { throw XCTSkip("The ink shader needs iOS 17") }
        // #E01020 inverts and rotates back to red 1.396, past white, as SwiftUI's folded filters keep it.
        let text = textColor(.quiet, .dark)
        let color = try rendered(UIColor(sRGB: 0xE01020), .quiet, colorScheme: .dark)
        let rotated = UIColor(red: 1.396, green: 0.581, blue: 0.643, alpha: 1)
        assertEqual(color, pixel(of: rotated.multiplied(by: text)))
    }

    func test_frozenPage_drawsBothColorSchemesLikeTheLivePage() throws {
        guard #available(iOS 17.0, *) else { throw XCTSkip("The ink shader needs iOS 17") }
        // Frozen bitmaps stand in for the page while the app has no GPU, so they must keep the theme ink.
        for scheme in [ColorScheme.light, .dark] {
            let frozen = try XCTUnwrap(QuranThemedImage.render(
                solidImage(.black),
                size: CGSize(width: 4, height: 4),
                scale: 1,
                themeStyle: .calm,
                colorScheme: scheme
            ))
            let cgImage = try XCTUnwrap(frozen.cgImage)
            let ink = pixel { $0.draw(cgImage, in: CGRect(x: 0, y: 0, width: 1, height: 1)) }
            assertEqual(ink, pixel(of: textColor(.calm, scheme)), "\(scheme)")
        }
    }

    func test_frozenPage_colorsInkLikeTheShader() throws {
        guard #available(iOS 17.0, *) else { throw XCTSkip("The ink shader needs iOS 17") }
        // Black, dark gray and mid gray ink, colored art, a bright color, white and see-through ink.
        let colors = [0x000000, 0x1C2127, 0x808080, 0x04943C, 0x5A4A42, 0xE01020, 0xFFFFFF].map { UIColor(sRGB: $0) }
            + [UIColor(white: 0, alpha: 0.5), UIColor(sRGB: 0x04943C).withAlphaComponent(0.5)]
        for style in ThemeStyle.styles {
            for scheme in [ColorScheme.light, .dark] {
                for color in colors {
                    let live = try rendered(color, style, colorScheme: scheme)
                    let frozen = try frozen(color, style, colorScheme: scheme)
                    assertEqual(frozen, live, "\(style) \(scheme) \(color)")
                }
            }
        }
    }

    /// Audio turns the page behind Control Center or on a locked phone, and the page that shows up missed
    /// `willResignActive`. Core Graphics draws the layers here, like the app without a GPU: it skips the ink shader.
    func test_pageShownWhileTheAppIsNotActive_drawsInkWithoutTheGPU() throws {
        guard #available(iOS 17.0, *) else { throw XCTSkip("The ink shader needs iOS 17") }
        let ink = try drawnWithoutGPU(QuranThemedImage(image: solidImage(.black), isAppActive: false))
        assertEqual(ink, pixel(of: textColor(.calm, .light)))

        let liveInk = try drawnWithoutGPU(QuranThemedImage(image: solidImage(.black), isAppActive: true))
        XCTAssertNotEqual(liveInk, ink, "The live page draws without the GPU, so this test proves nothing")
    }

    func test_frozenPage_keepsTheImageUpright() throws {
        let image = UIGraphicsImageRenderer(size: CGSize(width: 4, height: 4)).image { context in
            UIColor.black.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 4, height: 2))
        }
        let frozen = try XCTUnwrap(QuranThemedImage.render(
            image, size: CGSize(width: 4, height: 4), scale: 2, themeStyle: .original, colorScheme: .light
        ))
        XCTAssertEqual(frozen.size, CGSize(width: 4, height: 4))
        let cgImage = try XCTUnwrap(frozen.cgImage)
        XCTAssertEqual(alpha(of: cgImage.cropping(to: CGRect(x: 2, y: 1, width: 1, height: 1))), 255)
        XCTAssertEqual(alpha(of: cgImage.cropping(to: CGRect(x: 2, y: 6, width: 1, height: 1))), 0)
    }

    // MARK: Private

    private func drawnWithoutGPU(_ image: QuranThemedImage) throws -> [Int] {
        let view = image
            .frame(width: 40, height: 40)
            .environment(\.themeStyle, .calm)
            .environment(\.colorScheme, .light)
            .environment(\.themeColorSchemeOverride, .light)
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 40, height: 40))
        window.rootViewController = UIHostingController(rootView: view.ignoresSafeArea())
        window.makeKeyAndVisible()
        defer { window.isHidden = true }

        // Gives the measured size time to settle.
        let deadline = Date(timeIntervalSinceNow: 0.3)
        while Date() < deadline {
            window.layoutIfNeeded()
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.01))
        }
        return pixel { context in
            context.setFillColor(UIColor.white.cgColor)
            context.fill(CGRect(x: 0, y: 0, width: 1, height: 1))
            context.translateBy(x: -20, y: -20)
            window.layer.render(in: context)
        }
    }

    private func frozen(_ color: UIColor, _ style: ThemeStyle, colorScheme: ColorScheme) throws -> [Int] {
        let image = try XCTUnwrap(QuranThemedImage.render(
            solidImage(color), size: CGSize(width: 4, height: 4), scale: 1, themeStyle: style, colorScheme: colorScheme
        ))
        let cgImage = try XCTUnwrap(image.cgImage)
        return pixel { $0.draw(cgImage, in: CGRect(x: 0, y: 0, width: 1, height: 1)) }
    }

    private func alpha(of image: CGImage?) -> Int {
        guard let image else { return -1 }
        var data = [UInt8](repeating: 0, count: 4)
        data.withUnsafeMutableBytes { bytes in
            let context = CGContext(
                data: bytes.baseAddress, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                space: CGColorSpace(name: CGColorSpace.sRGB)!,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            )!
            context.draw(image, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        }
        return Int(data[3])
    }

    private func solidImage(_ color: UIColor) -> UIImage {
        UIGraphicsImageRenderer(size: CGSize(width: 4, height: 4)).image { context in
            color.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 4, height: 4))
        }
    }

    @available(iOS 16.0, *)
    private func rendered(
        _ color: UIColor,
        _ style: ThemeStyle,
        colorScheme: ColorScheme,
        themeColorScheme: ColorScheme? = nil
    ) throws -> [Int] {
        let renderer = ImageRenderer(content: QuranThemedImage(image: solidImage(color), isAppActive: true)
            .frame(width: 4, height: 4)
            .environment(\.themeStyle, style)
            .environment(\.colorScheme, colorScheme)
            .environment(\.themeColorSchemeOverride, themeColorScheme ?? colorScheme))
        let cgImage = try XCTUnwrap(renderer.cgImage)
        return pixel { $0.draw(cgImage, in: CGRect(x: 0, y: 0, width: 1, height: 1)) }
    }

    private func textColor(_ style: ThemeStyle, _ scheme: ColorScheme) -> UIColor {
        style.textColor.resolvedColor(with: scheme.traitCollection)
    }

    private func pixel(of color: UIColor) -> [Int] {
        pixel { context in
            context.setFillColor(color.cgColor)
            context.fill(CGRect(x: 0, y: 0, width: 1, height: 1))
        }
    }

    /// Draws into one sRGB pixel, so rendered and expected colors go through the same conversion.
    private func pixel(_ draw: (CGContext) -> Void) -> [Int] {
        var data = [UInt8](repeating: 0, count: 4)
        data.withUnsafeMutableBytes { bytes in
            let context = CGContext(
                data: bytes.baseAddress, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                space: CGColorSpace(name: CGColorSpace.sRGB)!,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            )!
            draw(context)
        }
        return data.prefix(3).map(Int.init)
    }

    private func assertEqual(_ actual: [Int], _ expected: [Int], _ message: String = "", line: UInt = #line) {
        let close = zip(actual, expected).allSatisfy { abs($0 - $1) <= 3 }
        XCTAssertTrue(close, "\(actual) is not \(expected) \(message)", line: line)
    }
}

private extension UIColor {
    convenience init(sRGB hex: Int) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: 1
        )
    }

    /// Multiplies sRGB components, as `colorMultiply` does.
    func multiplied(by other: UIColor) -> UIColor {
        var (r1, g1, b1, a1): (CGFloat, CGFloat, CGFloat, CGFloat) = (0, 0, 0, 0)
        var (r2, g2, b2, a2): (CGFloat, CGFloat, CGFloat, CGFloat) = (0, 0, 0, 0)
        getRed(&r1, green: &g1, blue: &b1, alpha: &a1)
        other.getRed(&r2, green: &g2, blue: &b2, alpha: &a2)
        return UIColor(red: r1 * r2, green: g1 * g2, blue: b1 * b2, alpha: 1)
    }
}
