//
//  SyncRevealOrbit.swift
//
//
//  Created by Mohamed Afifi on 2026-11-11.
//

import NoorUI
import SwiftUI

/// The app's gold calligraphy inside a faint ring, with the places that sync on it:
/// iPhone on the left, iPad on the right, and Quran.com at the bottom.
///
/// It's fixed artwork that the screen scales as a whole; only its labels follow the text size.
/// It's decorative: the copy beneath says the same thing, so VoiceOver skips it.
struct SyncRevealOrbit: View {
    // MARK: Internal

    /// The width and height the orbit takes at full size, nodes and labels included.
    static let size = CGSize(width: 292, height: 188)

    var body: some View {
        ZStack {
            Circle()
                // Fades in from nothing at the top, like the design.
                .strokeBorder(
                    LinearGradient(
                        stops: [
                            .init(color: Color.white.opacity(0), location: 0),
                            .init(color: Color.white.opacity(0.05), location: 0.25),
                            .init(color: Color.white.opacity(0.12), location: 0.5),
                            .init(color: Color.white.opacity(0.2), location: 0.75),
                            .init(color: Color.white.opacity(0.3), location: 1),
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 1
                )
            glyph
            node(symbol: .iPhone, label: "iPHONE", at: .leading)
            node(symbol: .iPad, label: "iPAD", at: .trailing)
            node(symbol: .website, label: "QURAN.COM", at: .bottom)
        }
        .frame(width: Self.ringLength, height: Self.ringLength)
        .frame(width: Self.size.width, height: Self.size.height, alignment: .top)
        // The nodes keep their places in every locale, like the artwork they are.
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
    }

    // MARK: Private

    /// Where a node sits on the ring.
    private enum Place {
        case leading
        case trailing
        case bottom

        // MARK: Internal

        var labelAlignment: Alignment {
            switch self {
            case .leading: .leading
            case .trailing: .trailing
            case .bottom: .bottom
            }
        }

        func offset(radius: CGFloat) -> CGSize {
            switch self {
            case .leading: CGSize(width: -radius, height: 0)
            case .trailing: CGSize(width: radius, height: 0)
            case .bottom: CGSize(width: 0, height: radius)
            }
        }
    }

    private typealias Palette = NightfallPalette

    private static let ringLength: CGFloat = 154
    private static let nodeLength: CGFloat = 32
    /// The point size that draws the symbols within the design's 16-point icon boxes.
    private static let symbolSize: CGFloat = 14
    /// The glyph asset pads its calligraphy, which draws about 79 × 76 at this size.
    private static let glyphLength: CGFloat = 106
    /// The gap between a device node and its label.
    private static let sideLabelSpacing: CGFloat = 12
    /// The gap between the Quran.com node and its label.
    private static let bottomLabelSpacing: CGFloat = 8

    private var glyph: some View {
        Image("app-glyph", bundle: .main)
            .renderingMode(.template)
            .resizable()
            .scaledToFit()
            .foregroundStyle(Palette.gold)
            .frame(width: Self.glyphLength, height: Self.glyphLength)
    }

    private func node(symbol: NoorSystemImage, label: String, at place: Place) -> some View {
        // Quran.com is gold, the devices white.
        let isQuranCom = place == .bottom
        let symbolColor = isQuranCom ? Palette.gold : Color.white.opacity(0.92)
        let strokeColor = isQuranCom ? Palette.gold.opacity(0.5) : Color.white.opacity(0.5)
        return symbol.image
            .font(.system(size: Self.symbolSize))
            .foregroundStyle(symbolColor)
            .frame(width: Self.nodeLength, height: Self.nodeLength)
            // A clear fill lets the night show through.
            .overlay(Circle().strokeBorder(strokeColor, lineWidth: 1))
            // The label hangs off the node without moving it off the ring.
            .overlay(alignment: place.labelAlignment) {
                SyncRevealOrbitLabel(text: label, color: isQuranCom ? Palette.gold : Color.white.opacity(0.92))
                    // Grows with the text size, short of crowding the ring.
                    .dynamicTypeSize(...DynamicTypeSize.xLarge)
                    .alignmentGuide(place.labelAlignment.horizontal) { dimensions in
                        switch place {
                        case .leading: dimensions[.trailing] + Self.sideLabelSpacing
                        case .trailing: dimensions[.leading] - Self.sideLabelSpacing
                        case .bottom: dimensions[HorizontalAlignment.center]
                        }
                    }
                    .alignmentGuide(place.labelAlignment.vertical) { dimensions in
                        place == .bottom
                            ? dimensions[.top] - Self.bottomLabelSpacing
                            : dimensions[VerticalAlignment.center]
                    }
            }
            .offset(place.offset(radius: Self.ringLength / 2))
    }
}

/// A small monospaced, letter-spaced label, spelled as given: "iPHONE" keeps its lowercase "i".
private struct SyncRevealOrbitLabel: View {
    // MARK: Internal

    let text: String
    let color: Color

    var body: some View {
        Text(verbatim: text)
            .font(.system(size: fontSize, design: .monospaced))
            .kerning(kerning)
            .foregroundStyle(color)
            .lineLimit(1)
            .fixedSize()
    }

    // MARK: Private

    @ScaledMetric(relativeTo: .caption2) private var fontSize = 10.0
    @ScaledMetric(relativeTo: .caption2) private var kerning = 1.1
}

#Preview {
    SyncRevealOrbit()
        .padding()
        .background(NightfallPalette.nightMiddle)
}
