//
//  AyahMenuTileLayout.swift
//

import SwiftUI

/// How the ayah menu lays out its top tiles.
enum AyahMenuTileArrangement: Equatable {
    /// Every tile in one row, at equal widths, with its icon above a one-line caption.
    case oneRow
    /// Two columns, with each icon beside a label that may wrap.
    case twoByTwo

    // MARK: Internal

    /// The width one row of equal tiles needs: every tile as wide as the widest one, plus the spacing between them.
    ///
    /// It's the widest tile, not the sum of the tiles, that decides, since every tile in the row gets the same
    /// width. A tile's width is its one-line label's, so this depends only on the language and the text size.
    static func oneRowWidth(tileWidths: [CGFloat], spacing: CGFloat) -> CGFloat {
        guard let widest = tileWidths.max() else {
            return 0
        }
        let count = CGFloat(tileWidths.count)
        return widest * count + spacing * (count - 1)
    }

    /// The width of each of `count` equal tiles that fill `availableWidth`.
    static func equalTileWidth(availableWidth: CGFloat, count: Int, spacing: CGFloat) -> CGFloat {
        guard count > 0 else {
            return 0
        }
        let totalSpacing = spacing * CGFloat(count - 1)
        return max(0, (availableWidth - totalSpacing) / CGFloat(count))
    }
}

/// Lays out tiles in one row at equal widths and equal heights.
///
/// Its ideal width is `AyahMenuTileArrangement.oneRowWidth`, so a `ViewThatFits` picks the row exactly when the
/// widest tile fits one equal share of the width. An `HStack` would ask for the sum of its tiles' widths, which can
/// fit while the widest tile doesn't.
@available(iOS 16.0, *)
struct AyahMenuTileRowLayout: Layout {
    let spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard !subviews.isEmpty else {
            return .zero
        }
        guard let width = proposal.width, width.isFinite else {
            let sizes = subviews.map { $0.sizeThatFits(.unspecified) }
            let width = AyahMenuTileArrangement.oneRowWidth(tileWidths: sizes.map(\.width), spacing: spacing)
            return CGSize(width: width, height: sizes.map(\.height).max() ?? 0)
        }
        return CGSize(width: width, height: height(tileWidth: tileWidth(in: width, subviews), subviews))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let tileWidth = tileWidth(in: bounds.width, subviews)
        let tileProposal = ProposedViewSize(width: tileWidth, height: bounds.height)
        for (index, subview) in subviews.enumerated() {
            let x = bounds.minX + CGFloat(index) * (tileWidth + spacing)
            subview.place(at: CGPoint(x: x, y: bounds.minY), proposal: tileProposal)
        }
    }

    // MARK: Private

    private func tileWidth(in width: CGFloat, _ subviews: Subviews) -> CGFloat {
        AyahMenuTileArrangement.equalTileWidth(availableWidth: width, count: subviews.count, spacing: spacing)
    }

    private func height(tileWidth: CGFloat, _ subviews: Subviews) -> CGFloat {
        subviews.map { $0.sizeThatFits(ProposedViewSize(width: tileWidth, height: nil)).height }.max() ?? 0
    }
}
