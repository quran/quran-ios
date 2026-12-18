//
//  TextInk.swift
//

import SwiftUI
import UIKit
import XCTest

/// The lines of dark ink in black text rendered on white, and the glyph-like blobs on each, to tell where
/// punctuation lands without reading the layout's internals.
///
/// Only the view's reported size is rendered, so ink drawn outside it is missing.
struct TextInk {
    struct Blob {
        var minX: Int
        var maxX: Int
        var minY: Int
        var maxY: Int

        var height: Int { maxY - minY + 1 }
    }

    struct Line {
        // MARK: Internal

        var minY: Int
        var maxY: Int
        var blobs: [Blob]

        /// A short blob first, like a comma, where a letter should be.
        var startsWithPunctuation: Bool {
            guard let first = blobs.first else {
                return false
            }
            return isSmall(first)
        }

        /// A short blob last that reaches below the baseline of the line's first letter, like a comma, and unlike
        /// a hyphen.
        var endsWithComma: Bool {
            guard let last = blobs.last, let letter = blobs.first(where: { !isSmall($0) }), blobs.count > 1 else {
                return false
            }
            return isSmall(last) && last.maxY > letter.maxY
        }

        // MARK: Private

        private var height: Int { maxY - minY + 1 }

        private func isSmall(_ blob: Blob) -> Bool {
            Double(blob.height) < 0.4 * Double(height)
        }
    }

    // MARK: Lifecycle

    /// Draws the view on the CPU, into a white bitmap. `ImageRenderer.cgImage` renders with Metal instead, which
    /// can time out on CI's virtual GPU and return an empty image.
    @MainActor
    init(rendering content: some View, width: CGFloat) throws {
        let renderer = ImageRenderer(
            content: content
                .foregroundStyle(Color.black)
                .environment(\.colorScheme, .light)
        )
        renderer.proposedSize = ProposedViewSize(width: width, height: nil)
        let scale: CGFloat = 3
        var rendered: (size: CGSize, width: Int, height: Int, pixels: [UInt8])?
        renderer.render(rasterizationScale: scale) { size, draw in
            let width = Int((size.width * scale).rounded(.up))
            let height = Int((size.height * scale).rounded(.up))
            var pixels = [UInt8](repeating: 255, count: width * height)
            let drawn = pixels.withUnsafeMutableBytes { bytes -> Bool in
                guard let context = CGContext(
                    data: bytes.baseAddress,
                    width: width,
                    height: height,
                    bitsPerComponent: 8,
                    bytesPerRow: width,
                    space: CGColorSpaceCreateDeviceGray(),
                    bitmapInfo: CGImageAlphaInfo.none.rawValue
                ) else {
                    return false
                }
                context.scaleBy(x: scale, y: scale)
                draw(context)
                return true
            }
            if drawn {
                rendered = (size, width, height, pixels)
            }
        }
        let (renderedSize, width, height, pixels) = try XCTUnwrap(rendered)
        size = renderedSize
        // The bitmap's first row is the image's top row.
        let isInk = { (x: Int, y: Int) in pixels[y * width + x] < 128 }

        var lines: [Line] = []
        var lineStart: Int?
        for y in 0 ... height {
            let rowHasInk = y < height && (0 ..< width).contains { isInk($0, y) }
            if rowHasInk, lineStart == nil {
                lineStart = y
            } else if !rowHasInk, let start = lineStart {
                lines.append(Self.line(from: start, to: y - 1, width: width, isInk: isInk))
                lineStart = nil
            }
        }
        self.lines = lines
    }

    // MARK: Internal

    let size: CGSize
    let lines: [Line]

    // MARK: Private

    private static func line(from minY: Int, to maxY: Int, width: Int, isInk: (Int, Int) -> Bool) -> Line {
        var blobs: [Blob] = []
        var current: Blob?
        for x in 0 ... width {
            let inkRows = x < width ? (minY ... maxY).filter { isInk(x, $0) } : []
            if let top = inkRows.first, let bottom = inkRows.last {
                if var blob = current {
                    blob.maxX = x
                    blob.minY = min(blob.minY, top)
                    blob.maxY = max(blob.maxY, bottom)
                    current = blob
                } else {
                    current = Blob(minX: x, maxX: x, minY: top, maxY: bottom)
                }
            } else if let blob = current {
                blobs.append(blob)
                current = nil
            }
        }
        return Line(minY: minY, maxY: maxY, blobs: blobs)
    }
}

/// English text at a fixed text size and typesetting language, so widths don't move with simulator settings.
enum EnglishLayout {
    static let locale = Locale(identifier: "en-CA")

    @available(iOS 17.0, *)
    static func pinned(_ content: some View, _ dynamicTypeSize: DynamicTypeSize = .large) -> some View {
        content
            .environment(\.locale, locale)
            .dynamicTypeSize(dynamicTypeSize)
            .typesettingLanguage(Locale.Language(identifier: "en"))
    }

    @available(iOS 17.0, *)
    @MainActor
    static func fittingSize(_ content: some View, width: CGFloat, _ dynamicTypeSize: DynamicTypeSize = .large) -> CGSize {
        UIHostingController(rootView: pinned(content, dynamicTypeSize))
            .sizeThatFits(in: CGSize(width: width, height: .greatestFiniteMagnitude))
    }
}
