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
        /// The colors fill the ayah menu on their own. Below accessibility sizes they keep one row, and the popover
        /// widens to fit them if the menu was narrower. At accessibility sizes one row is wider than the screen, so they
        /// wrap to the menu's width.
        case palette
        /// The colors are one of the ayah menu's rows. They wrap to the menu's width whenever one row doesn't fit,
        /// each gets a full tap area, and a checkmark marks the selected color.
        case menuRow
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
        row {
            ForEach(HighlightColor.sortedColors, id: \.self) { color in
                AsyncButton(
                    action: { await tapped(color) },
                    label: { colorLabel(color) }
                )
                .accessibilityLabel(color.localizedName)
                .accessibilityAddTraits(color == selectedColor ? .isSelected : [])
            }
            if let remove {
                AsyncButton(
                    action: remove,
                    label: { removeLabel }
                )
                .accessibilityLabel(l("ayah.menu.delete-highlight"))
            }
        }
    }

    // MARK: Private

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// Each menu row button's tap area. The areas touch, so the gap between circles is inside them.
    @ScaledMetric private var tapLength = 44.0
    private let minimumTapLength = 44.0
    @ScaledMetric private var removeLength = 26.0
    @ScaledMetric private var checkmarkSize = 15.0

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

    @ViewBuilder
    private func row(@ViewBuilder content: () -> some View) -> some View {
        if wraps, #available(iOS 16.0, *) {
            WrappingHStack(
                alignment: style == .menuRow ? .leading : .center,
                horizontalSpacing: spacing,
                verticalSpacing: spacing,
                fitContentWidth: true
            ) {
                content()
            }
        } else {
            HStack(spacing: spacing, content: content)
        }
    }
}

/// Centers the content in a square tap area of `length`, or leaves it as is when `length` is nil.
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
