//
//  NoteCircles.swift
//

import Localization
import QuranAnnotations
import SwiftUI
import UIx

/// The highlight colors as buttons, in `HighlightColor.sortedColors` order, with an optional Remove after them.
/// One of the ayah menu's rows, spread across it while the colors fit on one line, else wrapping from the leading
/// edge, with full tap areas and a checkmark on the selection.
struct NoteCircles: View {
    enum Item: Hashable {
        case color(HighlightColor)
        case remove
    }

    // MARK: Lifecycle

    init(
        selectedColor: HighlightColor?,
        tapped: @escaping @Sendable (HighlightColor) async -> Void,
        remove: AsyncAction? = nil
    ) {
        self.selectedColor = selectedColor
        self.tapped = tapped
        self.remove = remove
    }

    // MARK: Internal

    let selectedColor: HighlightColor?
    let tapped: @Sendable (HighlightColor) async -> Void
    let remove: AsyncAction?

    var body: some View {
        if #available(iOS 16.0, *) {
            ViewThatFits(in: .horizontal) {
                spreadRow
                wrappingStack
            }
        } else {
            let rows = Self.rows(of: items, perRow: itemsPerRowWithoutWrapping)
            if rows.count == 1 {
                spreadRow
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(rows, id: \.self) { row in
                        HStack(spacing: 0) {
                            buttons(row)
                        }
                    }
                }
            }
        }
    }

    /// Splits `items` into rows of `perRow`, in order; the last row may be shorter.
    static func rows(of items: [Item], perRow: Int) -> [[Item]] {
        let perRow = max(1, perRow)
        return stride(from: 0, to: items.count, by: perRow).map { start in
            Array(items[start ..< min(start + perRow, items.count)])
        }
    }

    // MARK: Private

    /// Each menu row button's tap area. The areas touch, so the gap between circles is inside them.
    @ScaledMetric private var tapLength = 44.0
    private let minimumTapLength = 44.0
    @ScaledMetric private var removeLength = 26.0
    @ScaledMetric private var checkmarkSize = 15.0

    private var items: [Item] {
        HighlightColor.sortedColors.map(Item.color) + (remove == nil ? [] : [.remove])
    }

    /// iOS 15 has no `WrappingHStack`, so a row holds as many tap areas as fit at the default text size and never
    /// widens the menu at larger sizes.
    private var itemsPerRowWithoutWrapping: Int {
        Int((Double(items.count) * minimumTapLength / tapAreaLength).rounded(.down))
    }

    /// Each tap area widens to an equal share of the row, so the gaps between the colors are tappable too.
    private var spreadRow: some View {
        HStack(spacing: 0) {
            buttons(items, fillsWidth: true)
        }
    }

    @available(iOS 16.0, *)
    private var wrappingStack: some View {
        WrappingHStack(
            alignment: .leading,
            horizontalSpacing: 0,
            verticalSpacing: 0,
            fitContentWidth: true
        ) {
            buttons(items)
        }
    }

    private func buttons(_ items: [Item], fillsWidth: Bool = false) -> some View {
        ForEach(items, id: \.self) { item in
            switch item {
            case .color(let color):
                AsyncButton(
                    action: { await tapped(color) },
                    label: { colorLabel(color, fillsWidth: fillsWidth) }
                )
                .accessibilityLabel(color.localizedName)
                .accessibilityAddTraits(color == selectedColor ? .isSelected : [])
            case .remove:
                if let remove {
                    AsyncButton(
                        action: remove,
                        label: { removeLabel(fillsWidth: fillsWidth) }
                    )
                    .accessibilityLabel(l("ayah.menu.delete-highlight"))
                }
            }
        }
    }

    private func colorLabel(_ color: HighlightColor, fillsWidth: Bool) -> some View {
        ZStack {
            NoteCircle(color: color.color, selected: color == selectedColor)
            if color == selectedColor {
                NoorSystemImage.checkmark.image
                    .font(.system(size: checkmarkSize, weight: .bold))
                    // The swatches are the same pastels in light and dark mode, so the checkmark stays dark on them.
                    .foregroundColor(.black.opacity(0.72))
            }
        }
        .modifier(TapArea(length: tapAreaLength, fillsWidth: fillsWidth))
    }

    private func removeLabel(fillsWidth: Bool) -> some View {
        NoorSystemImage.removeHighlight.image
            .resizable()
            .scaledToFit()
            .foregroundColor(.red)
            .frame(width: removeLength, height: removeLength)
            .modifier(TapArea(length: tapAreaLength, fillsWidth: fillsWidth))
    }

    /// The scaled tap length, but never below the minimum tap target at small text sizes.
    private var tapAreaLength: CGFloat {
        max(minimumTapLength, tapLength)
    }
}

private struct TapArea: ViewModifier {
    let length: CGFloat
    let fillsWidth: Bool

    func body(content: Content) -> some View {
        content
            .frame(width: length, height: length)
            .frame(maxWidth: fillsWidth ? .infinity : length)
            .contentShape(Rectangle())
    }
}

#Preview {
    NoteCircles(selectedColor: .green, tapped: { _ in }, remove: {})
        .padding(.horizontal)
        .background(.regularMaterial)
}
