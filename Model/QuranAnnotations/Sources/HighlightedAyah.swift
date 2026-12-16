#if QURAN_SYNC
//
//  HighlightedAyah.swift
//

import Foundation
import QuranKit

/// An ayah highlighted in a color, and when it last changed.
public struct HighlightedAyah: Hashable, Sendable {
    // MARK: Lifecycle

    public init(ayah: AyahNumber, color: HighlightColor, lastUpdated: Date) {
        self.ayah = ayah
        self.color = color
        self.lastUpdated = lastUpdated
    }

    // MARK: Public

    public let ayah: AyahNumber
    public let color: HighlightColor
    /// When the ayah was last highlighted or recolored. Highlights imported from older apps keep their original date.
    public let lastUpdated: Date
}
#endif
