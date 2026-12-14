//
//  AyahMenuRow.swift
//

import SwiftUI
import UIx

/// An ayah menu row: a symbol, a title, and an optional subtitle and accessory.
struct AyahMenuRow<Symbol: View, Accessory: View>: View {
    enum SubtitlePlacement {
        case inline
        case below
    }

    // MARK: Lifecycle

    init(
        title: String,
        subtitle: MultipartText? = nil,
        subtitlePlacement: SubtitlePlacement = .inline,
        isEnabled: Bool = true,
        isDestructive: Bool = false,
        action: @Sendable @escaping () async -> Void,
        @ViewBuilder symbol: () -> Symbol
    ) where Accessory == EmptyView {
        self.symbol = symbol()
        accessory = nil
        self.title = title
        self.subtitle = subtitle
        self.subtitlePlacement = subtitlePlacement
        self.isEnabled = isEnabled
        self.isDestructive = isDestructive
        self.action = action
    }

    init(
        title: String,
        subtitle: MultipartText? = nil,
        subtitlePlacement: SubtitlePlacement = .inline,
        isEnabled: Bool = true,
        isDestructive: Bool = false,
        action: @Sendable @escaping () async -> Void,
        accessory: Accessory?,
        @ViewBuilder symbol: () -> Symbol
    ) {
        self.symbol = symbol()
        self.accessory = accessory
        self.title = title
        self.subtitle = subtitle
        self.subtitlePlacement = subtitlePlacement
        self.isEnabled = isEnabled
        self.isDestructive = isDestructive
        self.action = action
    }

    // MARK: Internal

    let symbol: Symbol
    let accessory: Accessory?
    let title: String
    let subtitle: MultipartText?
    let subtitlePlacement: SubtitlePlacement
    let isEnabled: Bool
    let isDestructive: Bool
    let action: @Sendable () async -> Void
    @ScaledMetric var verticalPadding = 12

    var body: some View {
        AsyncButton(action: action) {
            Group {
                if dynamicTypeSize.isAccessibilitySize, #available(iOS 16.0, *) {
                    // The symbol goes above the text, so the text gets the row's full width and words don't break.
                    VStack(alignment: .leading) {
                        coloredSymbol
                        stacked
                    }
                } else {
                    HStack {
                        ZStack {
                            HighlightPaletteIcon()
                                .hidden()
                            coloredSymbol
                        }
                        content
                    }
                }
            }
            .padding(.horizontal)
            .padding(.vertical, verticalPadding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(BackgroundHighlightingStyle())
        .disabled(!isEnabled)
    }

    // MARK: Private

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var coloredSymbol: some View {
        symbol
            .foregroundColor(primaryColor)
    }

    private var primaryColor: Color {
        if !isEnabled {
            return .tertiaryLabel
        }
        return isDestructive ? .red : .label
    }

    private var secondaryColor: Color {
        isEnabled ? .secondaryLabel : .tertiaryLabel
    }

    /// Where the row doesn't fit on one line, the subtitle and accessory move under the title and the text wraps.
    @ViewBuilder private var content: some View {
        if #available(iOS 16.0, *) {
            ViewThatFits(in: .horizontal) {
                oneLine
                stacked
            }
        } else {
            oneLine
        }
    }

    private var oneLine: some View {
        HStack {
            label
            if let accessory {
                Spacer(minLength: 12)
                accessory
            }
        }
    }

    private var stacked: some View {
        VStack(alignment: .leading) {
            titleOverSubtitle(wraps: true)
            if let accessory {
                accessory
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder private var label: some View {
        switch subtitlePlacement {
        case .inline:
            HStack(spacing: 0) {
                Text(title)
                    .foregroundColor(primaryColor)
                if let subtitle {
                    Text(" ")
                    subtitle.view(ofSize: .footnote, allowsWrapping: false)
                        .foregroundColor(secondaryColor)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
            }
        case .below:
            titleOverSubtitle(wraps: false)
        }
    }

    private func titleOverSubtitle(wraps: Bool) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(title)
                .foregroundColor(primaryColor)
            if let subtitle {
                subtitle.view(ofSize: .footnote, allowsWrapping: wraps)
                    .foregroundColor(secondaryColor)
                    .lineLimit(wraps ? nil : 1)
                    .truncationMode(.tail)
            }
        }
    }
}
