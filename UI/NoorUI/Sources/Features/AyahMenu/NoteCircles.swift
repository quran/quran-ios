//
//  NoteCircles.swift
//

import Localization
import QuranAnnotations
import SwiftUI
import UIx

/// The highlight colors as buttons, in `HighlightColor.sortedColors` order, with an optional Remove after them.
struct NoteCircles: View {
    enum Style {
        /// The colors fill the ayah menu on their own: one row, widening the popover, until accessibility sizes,
        /// where one row is wider than the screen and they wrap.
        case palette
        /// One of the ayah menu's rows, wrapping to its width, with full tap areas and a checkmark on the selection.
        case menuRow
    }

    enum Item: Hashable {
        case color(HighlightColor)
        case remove
    }

    // MARK: Lifecycle

    init(
        selectedColor: HighlightColor?,
        style: Style = .palette,
        tapped: @escaping @Sendable (HighlightColor) async -> Void,
        remove: AsyncAction? = nil
    ) {
        self.selectedColor = selectedColor
        self.style = style
        self.tapped = tapped
        self.remove = remove
    }

    // MARK: Internal

    let selectedColor: HighlightColor?
    let style: Style
    let tapped: @Sendable (HighlightColor) async -> Void
    let remove: AsyncAction?

    var body: some View {
        if wraps, #available(iOS 16.0, *) {
            WrappingHStack(
                alignment: style == .menuRow ? .leading : .center,
                horizontalSpacing: spacing,
                verticalSpacing: spacing,
                fitContentWidth: true
            ) {
                buttons(items)
            }
        } else if style == .menuRow {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Self.rows(of: items, perRow: itemsPerRowWithoutWrapping), id: \.self) { row in
                    HStack(spacing: 0) {
                        buttons(row)
                    }
                }
            }
        } else {
            HStack(spacing: spacing) {
                buttons(items)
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

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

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

    private func buttons(_ items: [Item]) -> some View {
        ForEach(items, id: \.self) { item in
            switch item {
            case .color(let color):
                AsyncButton(
                    action: { await tapped(color) },
                    label: { colorLabel(color) }
                )
                .accessibilityLabel(color.localizedName)
                .accessibilityAddTraits(color == selectedColor ? .isSelected : [])
            case .remove:
                if let remove {
                    AsyncButton(
                        action: remove,
                        label: { removeLabel }
                    )
                    .accessibilityLabel(l("ayah.menu.delete-highlight"))
                }
            }
        }
    }

    private var wraps: Bool {
        switch style {
        case .palette: dynamicTypeSize.isAccessibilitySize
        case .menuRow: true
        }
    }

    private func colorLabel(_ color: HighlightColor) -> some View {
        ZStack {
            NoteCircle(color: color.color, selected: color == selectedColor)
            if style == .menuRow, color == selectedColor {
                NoorSystemImage.checkmark.image
                    .font(.system(size: checkmarkSize, weight: .bold))
                    // The swatches are the same pastels in light and dark mode, so the checkmark stays dark on them.
                    .foregroundColor(.black.opacity(0.72))
            }
        }
        .modifier(TapArea(length: style == .menuRow ? tapAreaLength : nil))
    }

    private var removeLabel: some View {
        NoorSystemImage.removeHighlight.image
            .resizable()
            .scaledToFit()
            .foregroundColor(.red)
            .frame(width: removeLength, height: removeLength)
            .modifier(TapArea(length: tapAreaLength))
    }

    /// The scaled tap length, but never below the minimum tap target at small text sizes.
    private var tapAreaLength: CGFloat {
        max(minimumTapLength, tapLength)
    }

    /// Between the palette's circles, the stacks' default spacing; the menu row's tap areas already include it.
    private var spacing: CGFloat? {
        switch style {
        case .palette: nil
        case .menuRow: 0
        }
    }
}

private struct TapArea: ViewModifier {
    let length: CGFloat?

    func body(content: Content) -> some View {
        if let length {
            content
                .frame(width: length, height: length)
                .contentShape(Rectangle())
        } else {
            content
        }
    }
}

#Preview("Palette") {
    NoteCircles(selectedColor: .blue, tapped: { _ in })
        .padding()
        .background(.regularMaterial)
}

#Preview("Menu Row") {
    NoteCircles(selectedColor: .green, style: .menuRow, tapped: { _ in }, remove: {})
        .padding(.horizontal)
        .background(.regularMaterial)
}
