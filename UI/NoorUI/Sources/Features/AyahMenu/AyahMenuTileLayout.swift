//
//  AyahMenuTileLayout.swift
//

import SwiftUI

/// How the ayah menu lays out its top tiles.
enum AyahMenuTileArrangement: Equatable {
    /// Every tile in one row, at equal widths, with its icon above a one-line caption.
    case oneRow
    /// Two columns, with each icon beside a one-line label.
    case twoByTwo
    /// One column of full-width tiles, with each icon beside a label that may wrap.
    case oneColumn

    // MARK: Internal

    /// The width rows of `columns` equal tiles need: every tile as wide as the widest one, plus the spacing between
    /// them.
    ///
    /// It's the widest tile, not the sum of the tiles, that decides, since every tile in a row gets the same width. A
    /// tile's width is its one-line label's, so this depends only on the language and the text size.
    static func idealWidth(tileWidths: [CGFloat], columns: Int, spacing: CGFloat) -> CGFloat {
        guard let widest = tileWidths.max(), columns > 0 else {
            return 0
        }
        let count = CGFloat(min(columns, tileWidths.count))
        return widest * count + spacing * (count - 1)
    }

    /// The tiles' indices, row by row, in rows of `columns`. Only the last row may have fewer.
    static func rows(tileCount: Int, columns: Int) -> [Range<Int>] {
        guard columns > 0 else {
            return []
        }
        return stride(from: 0, to: tileCount, by: columns).map { $0 ..< min($0 + columns, tileCount) }
    }

    /// The width of each of `count` equal tiles that fill `availableWidth`.
    ///
    /// A row with fewer tiles than the others, like a lone last tile, fills the width too, so it leaves no gap.
    static func equalTileWidth(availableWidth: CGFloat, count: Int, spacing: CGFloat) -> CGFloat {
        guard count > 0 else {
            return 0
        }
        let totalSpacing = spacing * CGFloat(count - 1)
        return max(0, (availableWidth - totalSpacing) / CGFloat(count))
    }

    /// How many tiles each row holds.
    func columns(tileCount: Int) -> Int {
        switch self {
        case .oneRow: tileCount
        case .twoByTwo: 2
        case .oneColumn: 1
        }
    }
}

/// Lays out tiles in rows of equal widths, where the tiles in a row share its tallest one's height.
///
/// Its ideal width is `AyahMenuTileArrangement.idealWidth`, so a `ViewThatFits` picks it exactly when the widest
/// tile fits one equal share of the width. An `HStack` would ask for the sum of its tiles' widths, which can fit while
/// the widest tile doesn't.
@available(iOS 16.0, *)
struct AyahMenuTileGridLayout: Layout {
    // MARK: Internal

    let columns: Int
    let spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard !subviews.isEmpty else {
            return .zero
        }
        guard let width = proposal.width, width.isFinite else {
            let sizes = subviews.map { $0.sizeThatFits(.unspecified) }
            let width = AyahMenuTileArrangement.idealWidth(tileWidths: sizes.map(\.width), columns: columns, spacing: spacing)
            let rowHeights = rows(subviews).map { row in row.map { sizes[$0].height }.max() ?? 0 }
            return CGSize(width: width, height: totalHeight(rowHeights))
        }
        return CGSize(width: width, height: totalHeight(rowFrames(in: width, subviews).map(\.height)))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in rowFrames(in: bounds.width, subviews) {
            for (column, index) in row.indices.enumerated() {
                let x = bounds.minX + CGFloat(column) * (row.tileWidth + spacing)
                subviews[index].place(
                    at: CGPoint(x: x, y: y),
                    proposal: ProposedViewSize(width: row.tileWidth, height: row.height)
                )
            }
            y += row.height + spacing
        }
    }

    // MARK: Private

    private struct RowFrame {
        let indices: Range<Int>
        let tileWidth: CGFloat
        let height: CGFloat
    }

    private func rows(_ subviews: Subviews) -> [Range<Int>] {
        AyahMenuTileArrangement.rows(tileCount: subviews.count, columns: columns)
    }

    private func rowFrames(in width: CGFloat, _ subviews: Subviews) -> [RowFrame] {
        rows(subviews).map { row in
            let tileWidth = AyahMenuTileArrangement.equalTileWidth(availableWidth: width, count: row.count, spacing: spacing)
            let tileProposal = ProposedViewSize(width: tileWidth, height: nil)
            let height = row.map { subviews[$0].sizeThatFits(tileProposal).height }.max() ?? 0
            return RowFrame(indices: row, tileWidth: tileWidth, height: height)
        }
    }

    private func totalHeight(_ rowHeights: [CGFloat]) -> CGFloat {
        rowHeights.reduce(0, +) + spacing * CGFloat(max(0, rowHeights.count - 1))
    }
}
