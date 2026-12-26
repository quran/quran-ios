//
//  MultipartText.swift
//
//
//  Created by Mohamed Afifi on 2023-07-14.
//

import Foundation
import Localization
import QuranKit
import QuranLocalization
import QuranText
import SwiftUI
import UIx

public struct HighlightingRange {
    // MARK: Lifecycle

    public init(
        _ range: Range<String.Index>,
        foregroundColor: Color? = nil,
        fontSize: MultipartText.FontSize? = nil,
        fontWeight: Font.Weight? = nil
    ) {
        self.range = range
        self.foregroundColor = foregroundColor
        self.fontSize = fontSize
        self.fontWeight = fontWeight
    }

    // MARK: Internal

    let range: Range<String.Index>
    let foregroundColor: Color?
    let fontSize: MultipartText.FontSize?
    let fontWeight: Font.Weight?

    /// Combines overlapping ranges, so a bold match inside smaller text keeps the smaller size.
    static func attributedString(_ text: String, ranges: [HighlightingRange], size: MultipartText.FontSize) -> AttributedString {
        var attributedString = AttributedString(text)
        let boundaries = Set(ranges.flatMap { [$0.range.lowerBound, $0.range.upperBound] }).sorted()
        for (lowerBound, upperBound) in zip(boundaries, boundaries.dropFirst()) {
            let covering = ranges.filter { $0.range.lowerBound <= lowerBound && upperBound <= $0.range.upperBound }
            guard !covering.isEmpty,
                  let start = AttributedString.Index(lowerBound, within: attributedString),
                  let end = AttributedString.Index(upperBound, within: attributedString)
            else {
                continue
            }
            if let foregroundColor = covering.last(where: { $0.foregroundColor != nil })?.foregroundColor {
                attributedString[start ..< end].foregroundColor = foregroundColor
            }
            let fontSize = covering.last(where: { $0.fontSize != nil })?.fontSize
            let fontWeight = covering.last(where: { $0.fontWeight != nil })?.fontWeight
            if fontSize != nil || fontWeight != nil {
                let font = (fontSize ?? size).plainFont
                attributedString[start ..< end].font = fontWeight.map { font.weight($0) } ?? font
            }
        }
        return attributedString
    }
}

struct TextPartView: View {
    // MARK: Internal

    let part: TextPart
    let size: MultipartText.FontSize
    /// How a wrapped reference's lines align.
    var alignment = HorizontalAlignment.leading
    var wrapsReferences = false
    /// Punctuation that ends a reference's last line, such as the comma after a sura name.
    var trailingPunctuation: String?
    /// Draws only a reference's part that can't break, with its punctuation.
    var rendersReferenceTail = false

    var body: some View {
        switch part {
        case .plain(let text):
            PlainTextPartView(text: text)
                .font(size.plainFont)
        case .highlighting(let text, let ranges, let lineLimit):
            highlighting(text: text, ranges: ranges)
                .optionalLineLimit(lineLimit)
                .font(size.plainFont)
        case .sura(let sura, let emphasizesSura, let nameStyle):
            QuranReferenceView(
                reference: .sura(sura, nameStyle: nameStyle),
                size: size,
                alignment: alignment,
                emphasizesSura: emphasizesSura,
                wrapsWhenNarrow: wrapsReferences,
                trailingPunctuation: trailingPunctuation,
                rendersTailOnly: rendersReferenceTail
            )
        case .ayah(let ayah, let emphasizesSura, let nameStyle):
            QuranReferenceView(
                reference: .ayah(ayah, nameStyle: nameStyle),
                size: size,
                alignment: alignment,
                emphasizesSura: emphasizesSura,
                wrapsWhenNarrow: wrapsReferences,
                trailingPunctuation: trailingPunctuation,
                rendersTailOnly: rendersReferenceTail
            )
        case .suras(let suras, let nameStyle):
            SuraNamesView(suras: suras, nameStyle: nameStyle, size: size)
        case .ayahs(let ayahs, let nameStyle):
            QuranReferenceView(
                reference: .ayahs(ayahs, nameStyle: nameStyle),
                size: size,
                alignment: alignment,
                wrapsWhenNarrow: wrapsReferences,
                trailingPunctuation: trailingPunctuation,
                rendersTailOnly: rendersReferenceTail
            )
        case .unbreakable(let parts) where wrapsReferences && parts.count == 2 && parts[1].plainText != nil:
            // Too wide for a line, the reference still wraps, with the text after it, like a range's " –", on its last line.
            TextPartView(
                part: parts[0],
                size: size,
                alignment: alignment,
                wrapsReferences: true,
                trailingPunctuation: parts[1].plainText
            )
        case .accessibilityLabeled(let parts, _), .unbreakable(let parts):
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                ForEach(0 ..< parts.count, id: \.self) { i in
                    TextPartView(part: parts[i], size: size)
                }
            }
        case .quran(let text, let quranFont, let color, let lineLimit, let highlighting):
            QuranTextView(
                text,
                font: size.quranFont(quranFont),
                highlighting: highlighting,
                fontOverrides: quranFont == .indoPak ? text.ayahMarkerRanges.map {
                    QuranTextFontOverride(
                        range: $0,
                        quranFont: .uthmanicHafs,
                        font: size.quranFont(.uthmanicHafs)
                    )
                } : []
            )
            .optionalLineLimit(lineLimit)
            .padding(.vertical, size.quranTextVerticalPadding(quranFont))
            .padding(quranTextPadding)
            .background(color)
        }
    }

    // MARK: Private

    @ScaledMetric private var quranTextPadding = 5

    private func highlighting(text: String, ranges: [HighlightingRange]) -> Text {
        Text(HighlightingRange.attributedString(text, ranges: ranges, size: size))
    }
}

private struct OptionalLineLimitModifier: ViewModifier {
    let lineLimit: Int?

    @ViewBuilder
    func body(content: Content) -> some View {
        if let lineLimit {
            content.lineLimit(lineLimit)
        } else {
            content
        }
    }
}

private extension View {
    func optionalLineLimit(_ lineLimit: Int?) -> some View {
        modifier(OptionalLineLimitModifier(lineLimit: lineLimit))
    }
}

enum TextPart {
    case plain(text: String)
    case highlighting(text: String, ranges: [HighlightingRange], lineLimit: Int?)
    case sura(Sura, emphasizesSura: Bool, nameStyle: SuraNameStyle = .standard)
    case ayah(AyahNumber, emphasizesSura: Bool, nameStyle: SuraNameStyle = .standard)
    case suras([Sura], nameStyle: SuraNameStyle)
    case ayahs(ClosedRange<AyahNumber>, nameStyle: SuraNameStyle = .standard)
    /// Parts that VoiceOver reads as `accessibilityText` instead of as their own text.
    case accessibilityLabeled([TextPart], accessibilityText: String)
    /// Parts a wrapping layout keeps on one line.
    case unbreakable([TextPart])
    case quran(
        text: QuranText,
        font: QuranFont,
        color: Color,
        lineLimit: Int?,
        highlighting: [HighlightingRange]
    )

    // MARK: Internal

    var plainText: String? {
        if case .plain(let text) = self {
            return text
        }
        return nil
    }

    func rawValue(locale: Locale) -> String {
        switch self {
        case .plain(let text), .highlighting(let text, _, _):
            text
        case .sura(let sura, _, let nameStyle):
            QuranReference.sura(sura, nameStyle: nameStyle).rawValue(locale: locale)
        case .ayah(let ayah, _, let nameStyle):
            QuranReference.ayah(ayah, nameStyle: nameStyle).rawValue(locale: locale)
        case .suras(let suras, let nameStyle):
            suras.map { QuranReference.sura($0, nameStyle: nameStyle).rawValue(locale: locale) }
                .joined(separator: SuraNamesView.separator)
        case .ayahs(let ayahs, let nameStyle):
            QuranReference.ayahs(ayahs, nameStyle: nameStyle).rawValue(locale: locale)
        case .accessibilityLabeled(let parts, _), .unbreakable(let parts):
            parts.map { $0.rawValue(locale: locale) }.joined()
        case .quran(let text, _, _, _, _):
            text.text
        }
    }

    /// Splits `.suras` into one fixed-size reference per sura with separators between them, so a
    /// wrapping layout breaks lines only between suras, never inside a name. `.accessibilityLabeled` parts wrap
    /// as their own parts, with the text between them kept on the line of the part before it, so a wrapped range
    /// never starts a line with its " – ". The view reads the whole text's `accessibilityText`, so they keep their label.
    var wrappingParts: [TextPart] {
        if case .accessibilityLabeled(let parts, _) = self {
            var lines: [[TextPart]] = []
            for part in parts.flatMap(\.wrappingParts) {
                if case .plain = part, !lines.isEmpty {
                    lines[lines.count - 1].append(part)
                } else {
                    lines.append([part])
                }
            }
            return lines.map { $0.count == 1 ? $0[0] : .unbreakable($0) }
        }
        guard case .suras(let suras, let nameStyle) = self else {
            return [self]
        }
        return suras.enumerated().flatMap { index, sura -> [TextPart] in
            let reference = TextPart.sura(sura, emphasizesSura: false, nameStyle: nameStyle)
            return index == 0 ? [reference] : [.plain(text: SuraNamesView.separator), reference]
        }
    }

    var accessibilityText: String {
        switch self {
        case .plain(let text), .highlighting(let text, _, _):
            text
        case .sura(let sura, _, _):
            QuranReference.sura(sura).accessibilityText
        case .ayah(let ayah, _, _):
            QuranReference.ayah(ayah).accessibilityText
        case .suras(let suras, _):
            suras.map { QuranReference.sura($0).accessibilityText }.joined(separator: l("list.separator.comma"))
        case .ayahs(let ayahs, _):
            QuranReference.ayahs(ayahs).accessibilityText
        case .accessibilityLabeled(_, let accessibilityText):
            accessibilityText
        case .unbreakable(let parts):
            parts.map(\.accessibilityText).joined()
        case .quran(let text, _, _, _, _):
            text.text
        }
    }
}

public struct MultipartText: ExpressibleByStringInterpolation {
    public struct StringInterpolation: StringInterpolationProtocol {
        // MARK: Lifecycle

        public init(literalCapacity: Int, interpolationCount: Int) {}

        // MARK: Public

        public mutating func appendLiteral(_ literal: String) {
            parts.append(.plain(text: literal))
        }

        public mutating func appendInterpolation(sura: Sura, emphasizingSura: Bool = false, nameStyle: SuraNameStyle = .standard) {
            parts.append(.sura(sura, emphasizesSura: emphasizingSura, nameStyle: nameStyle))
        }

        /// Appends the sura names separated by " · ". Wrapped lines break only between suras; a one-line
        /// view truncates the last name when no Arabic name shows.
        public mutating func appendInterpolation(suras: [Sura], nameStyle: SuraNameStyle = .standard) {
            parts.append(.suras(suras, nameStyle: nameStyle))
        }

        public mutating func appendInterpolation(
            ayah: AyahNumber,
            emphasizingSura: Bool = false,
            nameStyle: SuraNameStyle = .standard
        ) {
            parts.append(.ayah(ayah, emphasizesSura: emphasizingSura, nameStyle: nameStyle))
        }

        /// Appends the page's first sura and the localized page, such as "At-Tawbah, Page 200".
        public mutating func appendInterpolation(page: Page, nameStyle: SuraNameStyle = .standard) {
            let sura: MultipartText = "\(sura: page.startSura, nameStyle: nameStyle)"
            parts.append(contentsOf: MultipartText.localizedFormat("quran.page.location", sura, .text(page.localizedName)).parts)
        }

        public mutating func appendInterpolation(ayahRange range: ClosedRange<AyahNumber>) {
            parts.append(contentsOf: MultipartText.ayahRange(range).parts)
        }

        /// Each range as `ayahRange` writes it, separated by the localized list separator, a semicolon: list items
        /// can contain commas, and " · " already separates sura names.
        public mutating func appendInterpolation(ayahRanges ranges: [ClosedRange<AyahNumber>]) {
            for (index, range) in ranges.enumerated() {
                if index > 0 {
                    parts.append(.plain(text: l("list.separator")))
                }
                appendInterpolation(ayahRange: range)
            }
        }

        public mutating func appendInterpolation(
            quran text: QuranText,
            font: QuranFont,
            color: Color = .clear,
            lineLimit: Int? = nil,
            highlighting: [HighlightingRange] = []
        ) {
            parts.append(
                .quran(
                    text: text,
                    font: font,
                    color: color,
                    lineLimit: lineLimit,
                    highlighting: highlighting
                )
            )
        }

        public mutating func appendInterpolation(
            _ text: String,
            lineLimit: Int? = nil,
            highlighting: [HighlightingRange]
        ) {
            parts.append(.highlighting(text: text, ranges: highlighting, lineLimit: lineLimit))
        }

        public mutating func appendInterpolation(_ plain: String) {
            parts.append(.plain(text: plain))
        }

        public mutating func appendInterpolation(_ other: MultipartText) {
            parts.append(contentsOf: other.parts)
        }

        // MARK: Fileprivate

        fileprivate var parts: [TextPart] = []
    }

    // MARK: Lifecycle

    public init(stringInterpolation: StringInterpolation) {
        parts = stringInterpolation.parts
    }

    public init(stringLiteral value: StringLiteralType) {
        parts = [.plain(text: value)]
    }

    // MARK: Public

    public enum FontSize {
        case title3
        case body
        case subheadline
        case caption
        case footnote

        // MARK: Internal

        var plainFont: Font {
            switch self {
            case .title3: return .title3
            case .body: return .body
            case .subheadline: return .subheadline
            case .footnote: return .footnote
            case .caption: return .caption
            }
        }

        var suraFont: Font {
            switch self {
            case .title3: return .custom(.suraNames, size: 24, relativeTo: .title3)
            case .body: return .custom(.suraNames, size: 20, relativeTo: .body)
            case .subheadline: return .custom(.suraNames, size: 19, relativeTo: .subheadline)
            case .footnote: return .custom(.suraNames, size: 16, relativeTo: .footnote)
            case .caption: return .custom(.suraNames, size: 15, relativeTo: .caption)
            }
        }

        func quranFont(_ quranFont: QuranFont) -> Font {
            switch self {
            case .title3: return .custom(quranFont.fontName, size: 24, relativeTo: .title3)
            case .body: return .custom(quranFont.fontName, size: 20, relativeTo: .body)
            case .subheadline: return .custom(quranFont.fontName, size: 18, relativeTo: .subheadline)
            case .footnote: return .custom(quranFont.fontName, size: 16, relativeTo: .footnote)
            case .caption: return .custom(quranFont.fontName, size: 15, relativeTo: .caption)
            }
        }
    }

    public mutating func append(_ other: MultipartText) {
        parts.append(contentsOf: other.parts)
    }

    /// - Parameters:
    ///   - alignment: How wrapped lines align. Only its horizontal part is used: a line's parts always share
    ///     a baseline.
    ///   - wrapsWideReferences: Whether a sura or ayah reference wider than the whole line wraps,
    ///     coordinate under name, instead of overflowing. It needs `allowsWrapping`. A reference that fits keeps
    ///     its one-line layout either way. Off by default, so containers that size around rigid references,
    ///     like the Quran page header, keep their layout.
    public func view(
        ofSize size: FontSize,
        alignment: Alignment = .leading,
        allowsWrapping: Bool = true,
        wrapsWideReferences: Bool = false
    ) -> some View {
        MultiPartTextView(
            text: self,
            size: size,
            alignment: alignment,
            allowsWrapping: allowsWrapping,
            wrapsWideReferences: wrapsWideReferences
        )
    }

    // MARK: Public

    public var accessibilityText: String {
        parts.map(\.accessibilityText).joined()
    }

    // MARK: Internal

    var rawValue: String {
        rawValue(locale: .preferredLanguageLocale)
    }

    func rawValue(locale: Locale) -> String {
        parts.map { $0.rawValue(locale: locale) }.joined()
    }

    var parts: [TextPart]
}

extension MultipartText {
    public static func text(_ plain: String) -> MultipartText {
        MultipartText(stringLiteral: plain)
    }

    /// The range in `ClosedRange<AyahNumber>.localizedName`'s compact format, such as "Al-Baqarah 2:1–10".
    static func ayahRange(_ range: ClosedRange<AyahNumber>, language: Language? = nil) -> MultipartText {
        let start = range.lowerBound
        let end = range.upperBound
        let parts: [TextPart] = if let sura = range.wholeSura {
            [.sura(sura, emphasizesSura: false)]
        } else if start == end {
            [.ayah(start, emphasizesSura: false)]
        } else if start.sura == end.sura {
            [.ayahs(range)]
        } else {
            // On screen, a no-break space keeps the dash on the first reference's line; copied text keeps the
            // localized format's plain space.
            format(
                l("quran.range", language: language).replacingOccurrences(of: " –", with: "\u{00A0}–"),
                arguments: [
                    MultipartText(parts: [.ayah(start, emphasizesSura: false)]),
                    MultipartText(parts: [.ayah(end, emphasizesSura: false)]),
                ]
            ).parts
        }
        return MultipartText(parts: [
            .accessibilityLabeled(parts, accessibilityText: range.localizedAccessibilityName(language: language)),
        ])
    }

    private init(parts: [TextPart]) {
        self.parts = parts
    }
}

private struct MultiPartTextView: View {
    // MARK: Lifecycle

    let text: MultipartText
    let size: MultipartText.FontSize
    let alignment: Alignment
    let allowsWrapping: Bool
    let wrapsWideReferences: Bool

    var body: some View {
        let parts = allowsWrapping ? text.parts.flatMap(\.wrappingParts) : text.parts
        let wrapsReferences = allowsWrapping && wrapsWideReferences
        Group {
            if let punctuated = punctuatedParts(parts), #available(iOS 16.0, *) {
                // Keeps punctuation on the line before only where no word has to break for it. Otherwise the
                // punctuation is a part of its own, as at other text sizes.
                ViewThatFits(in: .horizontal) {
                    ZStack(alignment: Alignment(horizontal: alignment.horizontal, vertical: .top)) {
                        wrap {
                            ForEach(0 ..< punctuated.count, id: \.self) { i in
                                TextPartView(
                                    part: punctuated[i].part,
                                    size: size,
                                    alignment: alignment.horizontal,
                                    wrapsReferences: wrapsReferences,
                                    trailingPunctuation: punctuated[i].trailingPunctuation
                                )
                            }
                        }
                        .frame(minWidth: 0, idealWidth: 0)

                        // The narrowest line each punctuated reference needs sets this layout's ideal width.
                        ForEach(0 ..< punctuated.count, id: \.self) { i in
                            if let punctuation = punctuated[i].trailingPunctuation {
                                TextPartView(
                                    part: punctuated[i].part,
                                    size: size,
                                    alignment: alignment.horizontal,
                                    wrapsReferences: wrapsReferences,
                                    trailingPunctuation: punctuation,
                                    rendersReferenceTail: true
                                )
                                .fixedSize()
                                .hidden()
                            }
                        }
                    }
                    wrapped(parts, wrapsReferences: wrapsReferences)
                }
            } else {
                wrapped(parts, wrapsReferences: wrapsReferences)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text.accessibilityText)
    }

    // MARK: Private

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// At accessibility sizes, the parts with the punctuation that can't start a line kept with the reference before
    /// it, or `nil` where no reference is followed by such punctuation.
    private func punctuatedParts(_ parts: [TextPart]) -> [WrappingPart]? {
        guard allowsWrapping, dynamicTypeSize.isAccessibilitySize else {
            return nil
        }
        let punctuated = WrappingPart.keepingPunctuationWithPreviousPart(parts)
        return punctuated.contains { $0.trailingPunctuation != nil } ? punctuated : nil
    }

    private func wrapped(_ parts: [TextPart], wrapsReferences: Bool) -> some View {
        wrap {
            ForEach(0 ..< parts.count, id: \.self) { i in
                TextPartView(part: parts[i], size: size, alignment: alignment.horizontal, wrapsReferences: wrapsReferences)
            }
        }
    }

    /// Parts share a baseline, so a decorated sura name's glyph lines up with the text around it.
    @ViewBuilder
    private func wrap(@ViewBuilder content: () -> some View) -> some View {
        if !allowsWrapping {
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                content()
            }
            .lineLimit(1)
        } else if #available(iOS 16.0, *) {
            WrappingHStack(
                alignment: Alignment(horizontal: alignment.horizontal, vertical: .firstTextBaseline),
                horizontalSpacing: 0,
                fitContentWidth: true
            ) {
                content()
            }
        } else {
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                content()
            }
        }
    }
}
