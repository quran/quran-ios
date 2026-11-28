//
//  HighlightColorPickerLayout.swift
//

import CoreGraphics

/// Where `HighlightColorPicker` puts Remove and how wide each color is.
///
/// Each color's tap area is a slot, and the slots touch, so the spacing between circles lives inside them.
/// A slot never drops below the minimum tap length to keep Remove on the colors' line; only the drawn circle shrinks.
struct HighlightColorPickerLayout: Equatable {
    // MARK: Lifecycle

    /// - Parameters:
    ///   - width: The width the picker gets.
    ///   - colorCount: How many colors it shows.
    ///   - removeWidth: Remove's width with its divider, or `nil` when the picker has no Remove.
    ///   - circleLength: The circle's preferred length.
    ///   - spacing: The gap between circles.
    ///   - minimumTapLength: The smallest tap area a color may have.
    init(
        width: CGFloat,
        colorCount: Int,
        removeWidth: CGFloat?,
        circleLength: CGFloat,
        spacing: CGFloat,
        minimumTapLength: CGFloat
    ) {
        let count = CGFloat(max(colorCount, 1))
        let preferredSlot = max(minimumTapLength, circleLength) + spacing
        if let removeWidth {
            let inlineSlot = min(preferredSlot, (width - removeWidth) / count)
            isRemoveInline = inlineSlot >= minimumTapLength
            slotWidth = isRemoveInline ? inlineSlot : max(0, min(preferredSlot, width / count))
        } else {
            isRemoveInline = false
            slotWidth = max(0, min(preferredSlot, width / count))
        }
        self.circleLength = max(0, min(circleLength, slotWidth - spacing))
        tapHeight = max(minimumTapLength, self.circleLength)
    }

    // MARK: Internal

    /// Whether Remove sits beside the colors rather than on its own line below them.
    let isRemoveInline: Bool
    /// Each color's tap width; the slots touch.
    let slotWidth: CGFloat
    /// The drawn circle's length.
    let circleLength: CGFloat
    /// Each color's tap height.
    let tapHeight: CGFloat
}
