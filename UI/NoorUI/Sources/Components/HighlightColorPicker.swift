//
//  HighlightColorPicker.swift
//

import Localization
import QuranAnnotations
import SwiftUI
import UIx

public struct HighlightColorPicker: View {
    @Environment(\.accessibilityReduceMotion) private var accessibilityReduceMotion

    // MARK: Lifecycle

    public init(
        selectedColor: HighlightColor?,
        partiallySelectedColors: Set<HighlightColor> = [],
        onSelect: @escaping AsyncItemAction<HighlightColor>,
        onRemove: AsyncAction? = nil
    ) {
        self.selectedColor = selectedColor
        self.partiallySelectedColors = partiallySelectedColors
        self.onSelect = onSelect
        self.onRemove = onRemove
    }

    // MARK: Public

    public var body: some View {
        SingleAxisGeometryReader { width in
            content(width: width)
        }
        .overlay {
            // Measures the Remove button, so the layout knows whether it fits beside the colors.
            removeButton(showsDivider: true)
                .hidden()
                .accessibilityHidden(true)
                .allowsHitTesting(false)
                .onSizeChange { removeWidth = $0.width }
        }
        .animation(
            accessibilityReduceMotion ? nil : NoorAnimation.standard,
            value: onRemove != nil
        )
    }

    // MARK: Private

    @ScaledMetric private var circleLength = 36.0
    private let minimumTapLength: CGFloat = 44
    @ScaledMetric private var selectedStrokeWidth = 3.0
    @ScaledMetric private var dividerHeight = 24.0
    @ScaledMetric private var spacing = 8.0
    @ScaledMetric private var checkmarkSize = 17.0
    @State private var removeWidth: CGFloat = 0

    /// Keeps Remove beside the colors while every color keeps a full tap area, and otherwise moves it to its own line,
    /// so nothing is ever clipped.
    @ViewBuilder
    private func content(width: CGFloat) -> some View {
        let layout = HighlightColorPickerLayout(
            width: width,
            colorCount: HighlightColor.sortedColors.count,
            removeWidth: onRemove == nil ? nil : removeWidth,
            circleLength: circleLength,
            spacing: spacing,
            minimumTapLength: minimumTapLength
        )
        if layout.isRemoveInline {
            HStack(spacing: 0) {
                colors(layout)
                removeButton(showsDivider: true)
                    .transition(removeTransition)
            }
            .frame(maxWidth: .infinity)
        } else {
            VStack(spacing: spacing) {
                colors(layout)
                removeButton(showsDivider: false)
                    .transition(removeTransition)
            }
            .frame(maxWidth: .infinity)
        }
    }

    private var removeTransition: AnyTransition {
        .opacity.combined(with: .move(edge: .trailing))
    }

    private func colors(_ layout: HighlightColorPickerLayout) -> some View {
        // The tap areas touch; the gap between circles is inside them.
        HStack(spacing: 0) {
            ForEach(HighlightColor.sortedColors, id: \.self) { color in
                colorButton(
                    color: color,
                    layout: layout,
                    isSelected: selectedColor == color,
                    isPartiallySelected: partiallySelectedColors.contains(color),
                    accessibilityLabel: color.localizedName
                )
            }
        }
    }

    @ViewBuilder
    private func removeButton(showsDivider: Bool) -> some View {
        if let onRemove {
            HStack(spacing: spacing) {
                if showsDivider {
                    Capsule()
                        .fill(Color.separator)
                        .frame(width: 2, height: dividerHeight)
                        .accessibilityHidden(true)
                }

                AsyncButton(action: onRemove) {
                    Text(lAndroid("remove_button"))
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(Color.systemRed)
                        .frame(minHeight: minimumTapLength)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(l("ayah.menu.delete-highlight"))
            }
            .fixedSize()
        }
    }

    private let selectedColor: HighlightColor?
    private let partiallySelectedColors: Set<HighlightColor>
    private let onSelect: AsyncItemAction<HighlightColor>
    private let onRemove: AsyncAction?

    private func colorButton(
        color: HighlightColor,
        layout: HighlightColorPickerLayout,
        isSelected: Bool,
        isPartiallySelected: Bool,
        accessibilityLabel: String
    ) -> some View {
        AsyncButton {
            await onSelect(color)
        } label: {
            ZStack {
                Circle()
                    .fill(color.color)
                Circle()
                    .stroke(Color.separator.opacity(0.55), lineWidth: 1)

                if isSelected {
                    NoorSystemImage.checkmark.image
                        .font(.system(size: min(checkmarkSize, layout.circleLength / 2), weight: .bold))
                        .foregroundStyle(selectionColor)
                }

                if isSelected {
                    Circle()
                        .stroke(selectionColor, lineWidth: selectedStrokeWidth)
                } else if isPartiallySelected {
                    Circle()
                        .strokeBorder(
                            selectionColor,
                            style: StrokeStyle(
                                lineWidth: selectedStrokeWidth,
                                lineCap: .round,
                                dash: [selectedStrokeWidth * 1.5]
                            )
                        )
                }
            }
            .frame(width: layout.circleLength, height: layout.circleLength)
            .frame(width: layout.slotWidth, height: layout.tapHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityLabel)
        .accessibilityAddTraits(isSelected || isPartiallySelected ? .isSelected : [])
    }

    private var selectionColor: Color {
        Color.label.opacity(0.72)
    }
}

struct HighlightColorPicker_Previews: PreviewProvider {
    static var previews: some View {
        Group {
            HighlightColorPicker(
                selectedColor: .blue,
                partiallySelectedColors: [.pink, .green],
                onSelect: { _ in },
                onRemove: {}
            )
            HighlightColorPicker(
                selectedColor: nil,
                onSelect: { _ in }
            )
            .environment(\.sizeCategory, .accessibilityExtraExtraExtraLarge)
        }
        .padding()
        .previewLayout(.sizeThatFits)
    }
}
