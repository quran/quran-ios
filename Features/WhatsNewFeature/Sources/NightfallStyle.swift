//
//  NightfallStyle.swift
//
//
//  Created by Mohamed Afifi on 2026-09-29.
//

import SwiftUI
import UIKit
import UIx

/// The "Nightfall" reveals' fixed navy and gold, independent of the app accent and appearance.
enum NightfallPalette {
    // MARK: Internal

    static let gold = color(0xE2AF56)
    static let goldLight = color(0xF6D493)
    static let goldDark = color(0xB8893F)
    static let cream = color(0xFFF3D6)
    static let nightTop = color(0x00085A)
    static let nightMiddle = color(0x000A48)
    static let nightBottom = color(0x00062A)
    static let tileTop = color(0x000166)
    static let tileMiddle = color(0x000C52)
    static let tileBottom = color(0x00153F)
    static let continueText = color(0x000A3D)

    // MARK: Private

    private static func color(_ rgb: Int) -> Color {
        Color(UIColor(rgb: rgb))
    }
}

/// The gold capsule that confirms a reveal.
struct NightfallPrimaryButton: View {
    // MARK: Internal

    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.headline)
                .foregroundStyle(NightfallPalette.continueText)
                .padding(.horizontal)
                .padding(.vertical, verticalPadding)
                .frame(maxWidth: .infinity, minHeight: minHeight)
                .background(NightfallPalette.gold, in: Capsule())
        }
        .buttonStyle(.plain)
    }

    // MARK: Private

    @ScaledMetric(relativeTo: .headline) private var verticalPadding = 14.0

    /// The design height; the button grows beyond it with its text.
    private let minHeight: CGFloat = 52
}

extension View {
    /// Fades the view in while it rises into place.
    func revealRising(isVisible: Bool, distance: CGFloat) -> some View {
        opacity(isVisible ? 1 : 0)
            .offset(y: isVisible ? 0 : distance)
    }
}

/// Keeps a reveal still when it fits, and flashes the scroll indicators when the actions scroll
/// off-screen, where the system supports it.
struct NightfallScrollBehavior: ViewModifier {
    let flashesIndicators: Bool

    func body(content: Content) -> some View {
        if #available(iOS 17.0, *) {
            content
                .scrollBounceBehavior(.basedOnSize)
                .scrollIndicatorsFlash(trigger: flashesIndicators)
        } else if #available(iOS 16.4, *) {
            content.scrollBounceBehavior(.basedOnSize)
        } else {
            content
        }
    }
}
