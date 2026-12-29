//
//  QuietLinkButton.swift
//

import SwiftUI

/// A text-only button in the app tint, for the second action under the one button of a card or an empty state,
/// such as a link to the help page about it.
public struct QuietLinkButton: View {
    // MARK: Lifecycle

    /// - Parameter font: The font of the text the link sits under, when it isn't the card text's subheadline.
    public init(_ title: String, font: Font = .subheadline, action: @escaping () -> Void) {
        self.title = title
        self.font = font
        self.action = action
    }

    // MARK: Public

    public var body: some View {
        Button(action: action) {
            Text(title)
                .font(font)
                .foregroundStyle(Color.accentColor)
                .padding(.vertical, touchPadding)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        // The padding is only for the finger, so the layout doesn't grow by it.
        .padding(.vertical, -touchPadding)
    }

    // MARK: Private

    @ScaledMetric private var touchPadding = 10.0

    private let title: String
    private let font: Font
    private let action: () -> Void
}
