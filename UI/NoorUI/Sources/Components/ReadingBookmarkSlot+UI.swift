#if QURAN_SYNC
import Localization
import QuranAnnotations
import SwiftUI
import UIKit

public extension ReadingBookmarkSlot {
    /// Slots share the highlight color names.
    var displayName: String {
        switch self {
        case .teal:
            l("highlight.color.teal")
        case .orange:
            l("highlight.color.orange")
        case .red:
            l("highlight.color.red")
        }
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
    /// Light mode takes the color's increased-contrast variant; dark mode keeps the color.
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
#endif
