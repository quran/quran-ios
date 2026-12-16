//
//  AyahMenuTiles.swift
//

import Localization
import SwiftUI
import UIx

/// One of the ayah menu's top tiles, like Play or Share.
struct AyahMenuTile: Identifiable {
    let title: String
    let image: NoorSystemImage
    /// What VoiceOver reads after the title, like "to the end of Juz'".
    var accessibilityValue: String?
    let action: AsyncAction

    var id: String { title }
}

/// The ayah menu's top tiles: one row when the widest label fits one tile on one line, else two by two.
///
/// The choice depends only on the language and the text size, never on the ayah. Before iOS 16, the tiles are always
/// two by two.
struct AyahMenuTiles: View {
    // MARK: Internal

    let tiles: [AyahMenuTile]

    var body: some View {
        if #available(iOS 16.0, *) {
            ViewThatFits(in: .horizontal) {
                AyahMenuTileRowLayout(spacing: Self.spacing) {
                    ForEach(tiles) { tile in
                        AyahMenuTileButton(tile: tile, arrangement: .oneRow)
                    }
                }
                twoByTwo
            }
        } else {
            twoByTwo
        }
    }

    // MARK: Private

    private static let spacing = 6.0

    private var twoByTwo: some View {
        VStack(spacing: Self.spacing) {
            ForEach(Array(stride(from: 0, to: tiles.count, by: 2)), id: \.self) { start in
                HStack(spacing: Self.spacing) {
                    ForEach(tiles[start ..< min(start + 2, tiles.count)]) { tile in
                        AyahMenuTileButton(tile: tile, arrangement: .twoByTwo)
                    }
                    if start + 1 == tiles.count {
                        // A lone last tile keeps its column's width.
                        Color.clear
                            .frame(maxWidth: .infinity)
                    }
                }
                // The tiles in a row take the tallest one's height.
                .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

/// A tile in the ayah menu's neutral fill, with the standard pressed state.
struct AyahMenuTileButtonStyle: ButtonStyle {
    static let cornerRadius = 12.0

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(configuration.isPressed ? Color.systemFill : Color.clear)
            .background(Color.tertiarySystemFill)
            .clipShape(RoundedRectangle(cornerRadius: Self.cornerRadius, style: .continuous))
    }
}

private struct AyahMenuTileButton: View {
    // MARK: Internal

    let tile: AyahMenuTile
    let arrangement: AyahMenuTileArrangement

    var body: some View {
        if let accessibilityValue = tile.accessibilityValue {
            button
                .accessibilityValue(accessibilityValue)
        } else {
            button
        }
    }

    // MARK: Private

    @ScaledMetric private var iconSize = 24.0
    @ScaledMetric private var oneRowSpacing = 4.0
    @ScaledMetric private var oneRowVerticalPadding = 10.0
    /// Small, so the widest label fits its tile in as many languages as possible.
    @ScaledMetric private var oneRowHorizontalPadding = 2.0
    @ScaledMetric private var twoByTwoSpacing = 8.0
    @ScaledMetric private var twoByTwoPadding = 12.0

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// Spacing and padding stop growing past these, so a half-width tile keeps its width for the label.
    private static let maximumTwoByTwoSpacing = 10.0
    private static let maximumTwoByTwoPadding = 14.0

    private var button: some View {
        AsyncButton(action: tile.action) {
            content
                .foregroundColor(.label)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: alignment)
                .contentShape(Rectangle())
        }
        .buttonStyle(AyahMenuTileButtonStyle())
    }

    private var alignment: Alignment {
        switch arrangement {
        case .oneRow: .center
        case .twoByTwo: .leading
        }
    }

    @ViewBuilder private var content: some View {
        switch arrangement {
        case .oneRow:
            VStack(spacing: oneRowSpacing) {
                icon
                Text(tile.title)
                    .font(.caption)
                    .lineLimit(1)
            }
            .padding(.horizontal, oneRowHorizontalPadding)
            .padding(.vertical, oneRowVerticalPadding)
        case .twoByTwo:
            let spacing = min(twoByTwoSpacing, Self.maximumTwoByTwoSpacing)
            Group {
                if dynamicTypeSize.isAccessibilitySize {
                    // The icon goes above the label, like the menu's rows, so the label gets the tile's full width
                    // and words don't break.
                    VStack(alignment: .leading, spacing: spacing) {
                        icon
                        twoByTwoLabel
                    }
                } else {
                    HStack(spacing: spacing) {
                        icon
                        twoByTwoLabel
                    }
                }
            }
            .padding(min(twoByTwoPadding, Self.maximumTwoByTwoPadding))
        }
    }

    private var twoByTwoLabel: some View {
        Text(tile.title)
            .font(.subheadline)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var icon: some View {
        tile.image.image
            .font(.body)
            .frame(width: iconSize, height: iconSize)
            .accessibilityHidden(true)
    }
}

#Preview("Tiles") {
    let tiles = [
        AyahMenuTile(title: "Play", image: .play, accessibilityValue: "to the end of Juz'", action: {}),
        AyahMenuTile(title: "Repeat", image: .repeatRange, accessibilityValue: "selected verse", action: {}),
        AyahMenuTile(title: "Translation", image: .translation, action: {}),
        AyahMenuTile(title: "Share...", image: .share, action: {}),
    ]
    VStack(spacing: 24) {
        AyahMenuTiles(tiles: tiles)
        AyahMenuTiles(tiles: Array(tiles.prefix(2)) + [tiles[3]])
        AyahMenuTiles(tiles: tiles)
            .environment(\.dynamicTypeSize, .accessibility2)
    }
    .padding(.horizontal, 12)
    .frame(width: 320)
}
