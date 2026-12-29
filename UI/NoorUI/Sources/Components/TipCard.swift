//
//  TipCard.swift
//

import Localization
import SwiftUI
import UIx

/// A dismissible card that points the user to something, with an optional action.
public struct TipCard: View {
    // MARK: Lifecycle

    /// - Parameter link: A second, quiet action under the main one, such as a link to the help page about the tip.
    public init(
        title: String,
        text: String,
        image: NoorSystemImage,
        action: Action? = nil,
        link: Action? = nil,
        dismiss: @escaping () -> Void
    ) {
        self.init(title: title, text: text, action: action, link: link, dismiss: dismiss) {
            image.image
                .font(.title3.weight(.semibold))
                .foregroundStyle(Color.accentColor)
        }
    }

    /// Shows a custom icon in the system image's slot.
    /// - Parameter link: A second, quiet action under the main one, such as a link to the help page about the tip.
    public init(
        title: String,
        text: String,
        action: Action? = nil,
        link: Action? = nil,
        dismiss: @escaping () -> Void,
        @ViewBuilder icon: () -> some View
    ) {
        self.title = title
        self.text = text
        self.icon = AnyView(icon())
        self.action = action
        self.link = link
        self.dismiss = dismiss
    }

    // MARK: Public

    public struct Action {
        // MARK: Lifecycle

        public init(_ title: String, perform: @escaping () -> Void) {
            self.title = title
            self.perform = perform
        }

        // MARK: Internal

        let title: String
        let perform: () -> Void
    }

    public var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading) {
                    HStack(alignment: .top) {
                        iconSlot
                        Spacer(minLength: 0)
                        dismissButton
                    }
                    content
                }
            } else {
                HStack(alignment: .top) {
                    iconSlot
                    content
                    dismissButton
                }
            }
        }
        .padding()
        .background(Color.secondarySystemGroupedBackground)
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
    }

    // MARK: Private

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    @ScaledMetric private var imageSize = 36.0
    @ScaledMetric private var dismissSize = 24.0
    @ScaledMetric private var dismissTargetSize = 44.0
    @ScaledMetric private var cornerRadius = 20.0
    @ScaledMetric private var textSpacing = 4.0
    @ScaledMetric private var linkSpacing = 8.0

    private let title: String
    private let text: String
    private let icon: AnyView
    private let action: Action?
    private let link: Action?
    private let dismiss: () -> Void

    private var iconSlot: some View {
        icon
            .frame(width: imageSize, height: imageSize)
            .accessibilityHidden(true)
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: textSpacing) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.label)
                .accessibilityAddTraits(.isHeader)

            Text(text)
                .font(.subheadline)
                .foregroundStyle(Color.secondaryLabel)

            if let action {
                AccentCapsuleButton(action.title, action: action.perform)
                    .padding(.top, textSpacing)
            }

            if let link {
                QuietLinkButton(link.title, action: link.perform)
                    .padding(.top, linkSpacing)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var dismissButton: some View {
        Button(action: dismiss) {
            NoorSystemImage.cancel.image
                .font(.caption.weight(.bold))
                .foregroundStyle(Color.secondaryLabel)
                .frame(width: dismissSize, height: dismissSize)
                .background(Color.systemGray5, in: Circle())
                .frame(minWidth: dismissTargetSize, minHeight: dismissTargetSize)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(l("button.close"))
    }
}

#Preview {
    VStack {
        TipCard(
            title: "A tip with an action",
            text: "It points to something new and offers a way to see it.",
            image: .bookmark,
            action: TipCard.Action("Show Me") {},
            dismiss: {}
        )
        TipCard(
            title: "A tip with an action and a link",
            text: "The link is quiet, under the action it comes second to.",
            image: .bookmark,
            action: TipCard.Action("Show Me") {},
            link: TipCard.Action("What changed") {},
            dismiss: {}
        )
        TipCard(
            title: "A tip without an action",
            text: "Close it when you're done.",
            image: .bookmark,
            dismiss: {}
        )
        TipCard(
            title: "A tip with a custom icon",
            text: "The icon takes the same slot, so the text lines up.",
            dismiss: {}
        ) {
            HighlightPaletteIcon(size: 24)
        }
    }
    .padding()
    .frame(maxHeight: .infinity)
    .background(Color.systemGroupedBackground)
}
