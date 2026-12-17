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

    /// Each tile has its own image, unlike its title, which two tiles could share in some language.
    var id: NoorSystemImage { image }
}

/// The ayah menu's top tiles: one row when the widest label fits one tile on one line; else two by two when it fits
/// half the width on one line beside its icon; else one full-width tile per row. Before iOS 16, always two by two.
struct AyahMenuTiles: View {
    // MARK: Internal

    let tiles: [AyahMenuTile]

    var body: some View {
        if #available(iOS 16.0, *) {
            // Only the arrangement that fits exists, so VoiceOver reads each tile once.
            ViewThatFits(in: .horizontal) {
                grid(.oneRow)
                grid(.twoByTwo)
                grid(.oneColumn)
            }
        } else {
            twoByTwoStacks
        }
    }

    // MARK: Private

    private static let spacing = 6.0

    @available(iOS 16.0, *)
    private func grid(_ arrangement: AyahMenuTileArrangement) -> some View {
        AyahMenuTileGridLayout(columns: arrangement.columns(tileCount: tiles.count), spacing: Self.spacing) {
            ForEach(tiles) { tile in
                AyahMenuTileButton(tile: tile, arrangement: arrangement)
            }
        }
    }

    private var twoByTwoStacks: some View {
        VStack(spacing: Self.spacing) {
            ForEach(AyahMenuTileArrangement.rows(tileCount: tiles.count, columns: 2), id: \.self) { row in
                HStack(spacing: Self.spacing) {
                    ForEach(tiles[row]) { tile in
                        AyahMenuTileButton(tile: tile, arrangement: .twoByTwo)
                    }
                }
                // The tiles in a row take the tallest one's height.
                .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

struct AyahMenuTileButtonStyle: ButtonStyle {
    /// Every corner's radius: from iOS 26, the radius of the corners beside the popover's, 12 pt inside it, so they
    /// all match.
    static let cornerRadius: CGFloat = {
        if #available(iOS 26.0, *) {
            PopoverCorner.radius - 12
        } else {
            12
        }
    }()

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(configuration.isPressed ? Color.systemFill : Color.clear)
            .background(Color.tertiarySystemFill)
            .clipShapeConcentric(minimumRadius: Self.cornerRadius)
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
    /// Room on each side of a one-row label, growing with the text so larger labels aren't cramped; they move to two
    /// by two sooner instead. With the 11 pt caption, English's "Translation" fits one row at the default size.
    @ScaledMetric private var oneRowHorizontalPadding = 5.5
    @ScaledMetric private var besideSpacing = 8.0
    @ScaledMetric private var besidePadding = 12.0

    /// Spacing and padding stop growing past these, so a tile keeps its width for the label.
    private static let maximumBesideSpacing = 10.0
    private static let maximumBesidePadding = 14.0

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
        case .twoByTwo, .oneColumn: .leading
        }
    }

    @ViewBuilder private var content: some View {
        switch arrangement {
        case .oneRow:
            VStack(spacing: oneRowSpacing) {
                icon
                Text(tile.title)
                    .font(.caption2)
                    .lineLimit(1)
            }
            .padding(.horizontal, oneRowHorizontalPadding)
            .padding(.vertical, oneRowVerticalPadding)
        case .twoByTwo, .oneColumn:
            HStack(spacing: min(besideSpacing, Self.maximumBesideSpacing)) {
                icon
                besideLabel
            }
            .padding(min(besidePadding, Self.maximumBesidePadding))
        }
    }

    private var besideLabel: some View {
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
        AyahMenuTile(title: "Share", image: .share, action: {}),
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
