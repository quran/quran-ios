import Localization
import QuranAnnotations
import SwiftUI
import UIKit

public extension ReadingBookmarkSlot {
    /// The localized default for this slot, numbered like Quran.com's. Only a custom name is stored and synced.
    var displayName: String {
        let number = switch self {
        case .teal: 1
        case .orange: 2
        case .red: 3
        }
        return lFormat("bookmarks.reading.numbered-name", NumberFormatter.shared.format(number))
    }

    var color: UIColor {
        switch self {
        case .teal:
            .systemTeal
        case .orange:
            .systemOrange
        case .red:
            .systemRed
        }
    }

    var swiftUIColor: Color {
        Color(color)
    }

    /// The slot's color for a thin outline ribbon on a light bar, where teal and orange fall below 3:1 contrast.
    var outlineColor: UIColor {
        let color = color
        return UIColor { traits in
            guard traits.userInterfaceStyle != .dark else {
                return color.resolvedColor(with: traits)
            }
            let highContrast = UITraitCollection(traitsFrom: [traits, UITraitCollection(accessibilityContrast: .high)])
            return color.resolvedColor(with: highContrast)
        }
    }
}
