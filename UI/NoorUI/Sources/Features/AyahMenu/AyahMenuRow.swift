//
//  AyahMenuRow.swift
//

import SwiftUI
import UIx

struct AyahMenuRow<Symbol: View, Accessory: View>: View {
    enum SubtitlePlacement {
        case inline
        case below
    }

    // MARK: Lifecycle

    init(
        title: String,
        subtitle: MultipartText? = nil,
        subtitleLines: [MultipartText] = [],
        subtitlePlacement: SubtitlePlacement = .inline,
        horizontalPadding: CGFloat? = nil,
        isEnabled: Bool = true,
        isDestructive: Bool = false,
        action: @Sendable @escaping () async -> Void,
        @ViewBuilder symbol: () -> Symbol
    ) where Accessory == EmptyView {
        self.symbol = symbol()
        accessory = nil
        self.title = title
        self.subtitle = subtitle
        self.subtitleLines = subtitleLines
        self.subtitlePlacement = subtitlePlacement
        self.horizontalPadding = horizontalPadding
        self.isEnabled = isEnabled
        self.isDestructive = isDestructive
        self.action = action
    }

    init(
        title: String,
        subtitle: MultipartText? = nil,
        subtitleLines: [MultipartText] = [],
        subtitlePlacement: SubtitlePlacement = .inline,
        horizontalPadding: CGFloat? = nil,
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
        self.subtitleLines = subtitleLines
        self.subtitlePlacement = subtitlePlacement
        self.horizontalPadding = horizontalPadding
        self.isEnabled = isEnabled
        self.isDestructive = isDestructive
        self.action = action
    }

    // MARK: Internal

    let symbol: Symbol
    let accessory: Accessory?
    let title: String
    let subtitle: MultipartText?
    /// The lines `subtitle` breaks into where it doesn't fit one line, like a name over a location, instead of
    /// wrapping wherever its words fall. Empty to wrap `subtitle`.
    let subtitleLines: [MultipartText]
    let subtitlePlacement: SubtitlePlacement
    /// The inset before the symbol and after the text, or `nil` for the default.
    let horizontalPadding: CGFloat?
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
            .padding(.horizontal, horizontalPadding)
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
                Group {
                    if wraps, !subtitleLines.isEmpty, #available(iOS 16.0, *) {
                        ViewThatFits(in: .horizontal) {
                            oneLineSubtitle(subtitle)
                            VStack(alignment: .leading, spacing: 1) {
                                ForEach(0 ..< subtitleLines.count, id: \.self) { i in
                                    subtitleLines[i].view(ofSize: .footnote, wrapsWideReferences: true)
                                }
                            }
                        }
                    } else if wraps {
                        // A reading bookmark's location can be wider than the row at accessibility sizes.
                        subtitle.view(ofSize: .footnote, wrapsWideReferences: true)
                    } else {
                        oneLineSubtitle(subtitle)
                    }
                }
                .foregroundColor(secondaryColor)
            }
        }
    }

    private func oneLineSubtitle(_ subtitle: MultipartText) -> some View {
        subtitle.view(ofSize: .footnote, allowsWrapping: false)
            .lineLimit(1)
            .truncationMode(.tail)
    }
}
