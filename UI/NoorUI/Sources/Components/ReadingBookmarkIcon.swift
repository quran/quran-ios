//
//  ReadingBookmarkIcon.swift
//

import SwiftUI
import UIKit

public struct ReadingBookmarkIcon: View {
    // MARK: Lifecycle

    public init(style: Style) {
        self.style = style
    }

    // MARK: Public

    public enum Style {
        case outline
        case filled
    }

    /// Three stacked reading bookmarks, for the list of every reading bookmark, which SF Symbols has no glyph for.
    /// Use `NoorSystemImage.bookmark` or `.bookmarkOutline` for one reading bookmark.
    public static var stack: UIImage {
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: defaultSize, height: defaultSize))
        let image = renderer.image { context in
            let cgContext = context.cgContext
            cgContext.setLineWidth(stackLineWidth)
            cgContext.setLineJoin(.round)
            cgContext.setStrokeColor(UIColor.black.cgColor)
            // Back to front: each ribbon hides the ones behind it, then draws its outline.
            for origin in stackOrigins {
                let path = ribbonPath(in: CGRect(origin: origin, size: stackRibbonSize))
                cgContext.saveGState()
                cgContext.setBlendMode(.clear)
                cgContext.addPath(path)
                cgContext.fillPath()
                cgContext.restoreGState()
                cgContext.addPath(path)
                cgContext.strokePath()
            }
        }
        return image.withRenderingMode(.alwaysTemplate)
    }

    public var body: some View {
        style.systemImage.image
            .font(.system(size: symbolPointSize))
            .frame(width: size, height: size)
    }

    // MARK: Private

    private let style: Style
    private static let defaultSymbolPointSize: CGFloat = 17
    private static let defaultSize: CGFloat = 24
    private static let stackRibbonSize = CGSize(width: 10, height: 16)
    private static let stackOrigins = [CGPoint(x: 10.5, y: 1.5), CGPoint(x: 7, y: 4), CGPoint(x: 3.5, y: 6.5)]
    private static let stackLineWidth: CGFloat = 1.5
    @ScaledMetric private var symbolPointSize = defaultSymbolPointSize
    @ScaledMetric private var size = defaultSize

    private static func ribbonPath(in rect: CGRect) -> CGPath {
        let path = CGMutablePath()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY - rect.height * 0.24))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

extension ReadingBookmarkIcon.Style {
    var systemImage: NoorSystemImage {
        switch self {
        case .outline: .bookmarkOutline
        case .filled: .bookmark
        }
    }
}

#Preview {
    HStack {
        ReadingBookmarkIcon(style: .outline)
        ReadingBookmarkIcon(style: .filled)
            .foregroundColor(.accentColor)
        Image(uiImage: ReadingBookmarkIcon.stack)
    }
}
