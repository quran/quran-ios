//
//  QuranReference.swift
//

import Foundation
import Localization
import NoorFont
import QuranKit
import QuranLocalization
import SwiftUI
import UIKit

enum QuranReference {
    fileprivate enum ArabicName {
        case decoratedGlyph(String)
        case indoPakText(String)

        var text: String {
            switch self {
            case .decoratedGlyph(let text), .indoPakText(let text): text
            }
        }

        var isIndoPakText: Bool {
            if case .indoPakText = self {
                return true
            }
            return false
        }
    }

    case sura(Sura, nameStyle: SuraNameStyle = .standard)
    case ayah(AyahNumber, nameStyle: SuraNameStyle = .standard)
    /// Ayahs in one sura, such as "Al-Baqarah 2:1–10".
    case ayahs(ClosedRange<AyahNumber>, nameStyle: SuraNameStyle = .standard)

    // MARK: Internal

    var accessibilityText: String {
        switch self {
        case .sura(let sura, _):
            sura.localizedName()
        case .ayah(let ayah, _):
            ayah.localizedName
        case .ayahs(let ayahs, _):
            ayahs.localizedAccessibilityName()
        }
    }

    fileprivate var decoratedGlyph: String {
        let codePoint = Self.decoratedSuraNameCodePoints[sura.suraNumber - 1]
        return String(UnicodeScalar(codePoint)!)
    }

    fileprivate var arabicName: ArabicName {
        if sura.quran == .hafsIndoPak {
            return .indoPakText(sura.localizedName(language: .arabic))
        }
        return .decoratedGlyph(decoratedGlyph)
    }

    func localizedName(locale: Locale) -> String? {
        if nameStyle == .text, locale.isArabicLanguage {
            return sura.localizedName(language: .arabic)
        }
        return locale.isArabicLanguage ? nil : sura.localizedName()
    }

    func coordinate(locale: Locale) -> String? {
        switch self {
        case .sura:
            nil
        case .ayah(let ayah, _):
            ayah.localizedCoordinate(locale: locale)
        case .ayahs(let ayahs, _):
            ayahs.localizedCoordinates(locale: locale)
        }
    }

    func rawValue(locale: Locale) -> String {
        var components = [String]()
        if let localizedName = localizedName(locale: locale) {
            components.append(localizedName)
        }
        if showsArabicName(locale: locale) {
            components.append(arabicName.text)
        }

        let suraReference = components.joined(separator: " ")
        if let coordinate = coordinate(locale: locale) {
            return "\(suraReference) \(coordinate)"
        }
        return suraReference
    }

    func attributedString(
        size: MultipartText.FontSize,
        locale: Locale,
        emphasizesSura: Bool = false
    ) -> NSAttributedString {
        let result = NSMutableAttributedString()
        if let localizedName = localizedName(locale: locale) {
            result.append(NSAttributedString(
                string: localizedName,
                attributes: [.font: size.plainUIFont(emphasized: emphasizesSura)]
            ))
        }

        if showsArabicName(locale: locale) {
            if result.length > 0 {
                result.append(NSAttributedString(string: " "))
            }
            let arabicNameFont: UIFont = switch arabicName {
            case .decoratedGlyph: size.suraUIFont
            case .indoPakText: size.quranUIFont(.indoPak)
            }
            result.append(NSAttributedString(string: arabicName.text, attributes: [.font: arabicNameFont]))
        }

        if let coordinate = coordinate(locale: locale) {
            result.append(NSAttributedString(
                string: " \(coordinate)",
                attributes: [.font: size.plainUIFont]
            ))
        }
        return result
    }

    private var nameStyle: SuraNameStyle {
        switch self {
        case .sura(_, let nameStyle):
            nameStyle
        case .ayah(_, let nameStyle), .ayahs(_, let nameStyle):
            nameStyle
        }
    }

    func showsArabicName(locale: Locale) -> Bool {
        switch nameStyle {
        case .standard: locale.isArabicLanguage
        case .decorated: true
        case .text: false
        }
    }

    // MARK: Private

    private var sura: Sura {
        switch self {
        case .sura(let sura, _):
            sura
        case .ayah(let ayah, _):
            ayah.sura
        case .ayahs(let ayahs, _):
            ayahs.lowerBound.sura
        }
    }

    private static let decoratedSuraNameCodePoints = [
        0xE904, 0xE905, 0xE906, 0xE907, 0xE908, 0xE90B,
        0xE90C, 0xE90D, 0xE90E, 0xE90F, 0xE910, 0xE911,
        0xE912, 0xE913, 0xE914, 0xE915, 0xE916, 0xE917,
        0xE918, 0xE919, 0xE91A, 0xE91B, 0xE91C, 0xE91D,
        0xE91E, 0xE91F, 0xE920, 0xE921, 0xE922, 0xE923,
        0xE924, 0xE925, 0xE926, 0xE92E, 0xE92F, 0xE930,
        0xE931, 0xE909, 0xE90A, 0xE927, 0xE928, 0xE929,
        0xE92A, 0xE92B, 0xE92C, 0xE92D, 0xE932, 0xE902,
        0xE933, 0xE934, 0xE935, 0xE936, 0xE937, 0xE938,
        0xE939, 0xE93A, 0xE93B, 0xE93C, 0xE900, 0xE901,
        0xE941, 0xE942, 0xE943, 0xE944, 0xE945, 0xE946,
        0xE947, 0xE948, 0xE949, 0xE94A, 0xE94B, 0xE94C,
        0xE94D, 0xE94E, 0xE94F, 0xE950, 0xE951, 0xE952,
        0xE93D, 0xE93E, 0xE93F, 0xE940, 0xE953, 0xE954,
        0xE955, 0xE956, 0xE957, 0xE958, 0xE959, 0xE95A,
        0xE95B, 0xE95C, 0xE95D, 0xE95E, 0xE95F, 0xE960,
        0xE961, 0xE962, 0xE963, 0xE964, 0xE965, 0xE966,
        0xE967, 0xE968, 0xE969, 0xE96A, 0xE96B, 0xE96C,
        0xE96D, 0xE96E, 0xE96F, 0xE970, 0xE971, 0xE972,
    ]
}

struct QuranReferenceView: View {
    // MARK: Lifecycle

    init(
        reference: QuranReference,
        size: MultipartText.FontSize,
        alignment: HorizontalAlignment = .leading,
        emphasizesSura: Bool = false,
        wrapsWhenNarrow: Bool = false,
        trailingPunctuation: String? = nil,
        rendersTailOnly: Bool = false
    ) {
        self.reference = reference
        self.size = size
        self.alignment = alignment
        self.emphasizesSura = emphasizesSura
        self.wrapsWhenNarrow = wrapsWhenNarrow
        self.trailingPunctuation = trailingPunctuation
        self.rendersTailOnly = rendersTailOnly
    }

    // MARK: Internal

    let reference: QuranReference
    let size: MultipartText.FontSize
    /// How the lines align where the coordinate moves under the name.
    let alignment: HorizontalAlignment
    let emphasizesSura: Bool
    /// Whether a reference wider than the space it gets moves its coordinate under a wrapping name,
    /// instead of overflowing. Where it fits, it keeps its one-line layout.
    let wrapsWhenNarrow: Bool
    /// Punctuation that ends the reference's last line, such as the comma after a sura name, at accessibility text
    /// sizes. It never starts a line of its own, and the reference's size includes it.
    let trailingPunctuation: String?
    /// Draws only the part of the reference that can't break, with its punctuation, to measure the narrowest
    /// line the punctuated reference needs.
    let rendersTailOnly: Bool

    @Environment(\.locale) var locale

    var body: some View {
        if rendersTailOnly {
            tail
        } else if wrapsWhenNarrow, #available(iOS 16.0, *) {
            ViewThatFits(in: .horizontal) {
                oneLine
                if let punctuated = punctuatedNameOnly {
                    labeled(nameJoinedWithPunctuation(punctuated.name, punctuated.punctuation))
                } else {
                    stacked
                    if dynamicTypeSize.isAccessibilitySize,
                       reference.localizedName(locale: locale) != nil,
                       reference.showsArabicName(locale: locale)
                    {
                        nameAboveArabicName
                    }
                }
            }
        } else {
            oneLine
        }
    }

    func nameText(_ name: String) -> Text {
        // A nil weight would drop one set by an enclosing view, like a toast's semibold title.
        let text = Text(name).font(size.plainFont)
        return emphasizesSura ? text.fontWeight(.heavy) : text
    }

    func coordinateText(_ coordinate: String) -> some View {
        Text(coordinate)
            .font(size.plainFont)
            .environment(\.layoutDirection, .leftToRight)
    }

    func labeled(_ content: some View) -> some View {
        Group {
            if reference.showsArabicName(locale: locale) {
                // Hidden struts on the row's baseline keep rows with an Arabic name the same height whatever sits
                // beside the name. A plain-text line keeps a glyph alone as tall as a glyph beside text, like " · "
                // between sura names: depending on the typesetting language, either font can descend further. A
                // Madani glyph keeps IndoPak rows as tall as Madani ones, whatever the system font's
                // language-dependent line metrics are.
                ZStack(alignment: Alignment(horizontal: .center, vertical: .firstTextBaseline)) {
                    if reference.arabicName.isIndoPakText {
                        decoratedGlyph(reference.decoratedGlyph)
                            .hidden()
                            .frame(width: 0)
                    }
                    Text(" ")
                        .font(size.plainFont)
                        .hidden()
                        .frame(width: 0)
                    content
                }
            } else {
                content
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(reference.accessibilityText)
    }

    // MARK: Private

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric private var spacing = 4

    var oneLine: some View {
        labeled(endingWithPunctuation(names))
            .fixedSize()
    }

    private var stacked: some View {
        labeled(
            VStack(alignment: alignment, spacing: 0) {
                if trailingPunctuation != nil, reference.coordinate(locale: locale) == nil {
                    endingWithPunctuation(
                        HStack(alignment: .firstTextBaseline, spacing: spacing) {
                            suraName
                        }
                    )
                } else {
                    HStack(alignment: .firstTextBaseline, spacing: spacing) {
                        suraName
                    }
                    if let coordinate = reference.coordinate(locale: locale) {
                        endingWithPunctuation(coordinateText(coordinate))
                    }
                }
            }
        )
        .fixedSize(horizontal: false, vertical: true)
    }

    /// For a name too wide to share a line with its Arabic name at accessibility sizes, which then goes on a line
    /// of its own under it, instead of beside the name's wrapped lines.
    private var nameAboveArabicName: some View {
        VStack(alignment: alignment, spacing: 0) {
            localizedName
            if let coordinate = reference.coordinate(locale: locale) {
                labeled(arabicName)
                endingWithPunctuation(coordinateText(coordinate))
            } else {
                labeled(endingWithPunctuation(arabicName))
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(reference.accessibilityText)
        .fixedSize(horizontal: false, vertical: true)
    }

    private var names: some View {
        HStack(alignment: .firstTextBaseline, spacing: spacing) {
            suraName

            if let coordinate = reference.coordinate(locale: locale) {
                coordinateText(coordinate)
            }
        }
    }

    @ViewBuilder private var suraName: some View {
        localizedName
        arabicName
    }

    @ViewBuilder private var localizedName: some View {
        if let localizedName = reference.localizedName(locale: locale) {
            nameText(localizedName)
        }
    }

    @ViewBuilder var arabicName: some View {
        if reference.showsArabicName(locale: locale) {
            switch reference.arabicName {
            case .decoratedGlyph(let text):
                decoratedGlyph(text)
            case .indoPakText(let text):
                // Noorehira's tall line box overflows the row instead of sizing or spacing it.
                Text(text)
                    .font(size.quranFont(.indoPak))
                    .fixedSize()
                    .frame(height: 0)
                    .ignoringSpacing()
            }
        }
    }

    private func decoratedGlyph(_ text: String) -> some View {
        Text(text)
            .font(size.suraFont)
    }
}

private extension View {
    /// Leaves the spacing between this view's container and its neighbors as if this view weren't there.
    @ViewBuilder
    func ignoringSpacing() -> some View {
        if #available(iOS 16.0, *) {
            IgnoringSpacingLayout {
                self
            }
        } else {
            self
        }
    }
}

@available(iOS 16.0, *)
private struct IgnoringSpacingLayout: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        subviews.first?.sizeThatFits(proposal) ?? .zero
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, proposal: proposal)
    }

    func spacing(subviews: Subviews, cache: inout ()) -> ViewSpacing {
        ViewSpacing()
    }

    func explicitAlignment(
        of guide: VerticalAlignment,
        in bounds: CGRect,
        proposal: ProposedViewSize,
        subviews: Subviews,
        cache: inout ()
    ) -> CGFloat? {
        subviews.first?.dimensions(in: proposal)[explicit: guide].map { bounds.minY + $0 }
    }
}

/// Sura names separated by " · " on one line.
struct SuraNamesView: View {
    // MARK: Internal

    static let separator = " · "

    let suras: [Sura]
    let nameStyle: SuraNameStyle
    let size: MultipartText.FontSize

    var body: some View {
        let references = suras.map { QuranReference.sura($0, nameStyle: nameStyle) }
        if references.contains(where: { $0.showsArabicName(locale: locale) }) {
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                ForEach(Array(references.enumerated()), id: \.offset) { index, reference in
                    if index > 0 {
                        // Right to left, Text lays out both spaces of " · " on the dot's left, so the name on its right
                        // would touch it.
                        Text(Self.separator)
                            .font(size.plainFont)
                            .environment(\.layoutDirection, .leftToRight)
                    }
                    QuranReferenceView(reference: reference, size: size)
                }
            }
        } else {
            Text(references.compactMap { $0.localizedName(locale: locale) }.joined(separator: Self.separator))
                .font(size.plainFont)
        }
    }

    // MARK: Private

    @Environment(\.locale) private var locale
}

extension MultipartText.FontSize {
    var plainUIFont: UIFont {
        UIFont.preferredFont(forTextStyle: uiTextStyle)
    }

    var suraUIFont: UIFont {
        UIFontMetrics(forTextStyle: uiTextStyle).scaledFont(
            for: UIFont(.suraNames, size: suraPointSize)
        )
    }

    func quranUIFont(_ quranFont: QuranFont) -> UIFont {
        UIFontMetrics(forTextStyle: uiTextStyle).scaledFont(
            for: UIFont(quranFont.fontName, size: quranPointSize)
        )
    }

    func plainUIFont(emphasized: Bool) -> UIFont {
        guard emphasized else { return plainUIFont }
        return UIFont.systemFont(ofSize: plainUIFont.pointSize, weight: .heavy)
    }

    func quranUIFont(_ quranFont: QuranFont, emphasized: Bool) -> UIFont {
        guard emphasized,
              let descriptor = quranUIFont(quranFont).fontDescriptor.withSymbolicTraits(.traitBold)
        else {
            return quranUIFont(quranFont)
        }
        return UIFont(descriptor: descriptor, size: quranUIFont(quranFont).pointSize)
    }

    func quranTextVerticalPadding(_ quranFont: QuranFont) -> CGFloat {
        guard quranFont == .indoPak else {
            return 0
        }
        let excessLineHeight = quranUIFont(.indoPak).lineHeight - quranUIFont(.uthmanicHafs).lineHeight
        return -max(0, excessLineHeight / 2)
    }

    var uiTextStyle: UIFont.TextStyle {
        switch self {
        case .title3: .title3
        case .body: .body
        case .subheadline: .subheadline
        case .caption: .caption1
        case .footnote: .footnote
        }
    }

    private var suraPointSize: CGFloat {
        switch self {
        case .title3: 24
        case .body: 20
        case .subheadline: 19
        case .caption: 15
        case .footnote: 16
        }
    }

    private var quranPointSize: CGFloat {
        switch self {
        case .title3: 24
        case .body: 20
        case .subheadline: 18
        case .caption: 15
        case .footnote: 16
        }
    }
}

// MARK: - Previews

@MainActor
private struct QuranReferencePreview: View {
    init(quran: Quran) {
        self.quran = quran
        if UIFont(name: "icomoon", size: 20) == nil {
            FontName.registerFonts()
        }
    }

    let quran: Quran

    var body: some View {
        NoorList {
            references("standard", style: .standard)
            references("decorated", style: .decorated)
            references("text", style: .text)
        }
    }

    private func references(_ title: String, style: SuraNameStyle) -> some View {
        Section(title) {
            MultipartText("\(sura: quran.suras[0], nameStyle: style)")
                .view(ofSize: .body)
            MultipartText("\(ayah: quran.suras[0].verses[5], nameStyle: style)")
                .view(ofSize: .body)
            MultipartText("\(page: quran.pages[199], nameStyle: style)")
                .view(ofSize: .body)
        }
        .textCase(nil)
    }
}

#Preview("English · Madani") {
    QuranReferencePreview(quran: .hafsMadani1405)
        .environment(\.locale, Locale(identifier: "en"))
        .environment(\.layoutDirection, .leftToRight)
}

#Preview("Arabic · Madani") {
    QuranReferencePreview(quran: .hafsMadani1405)
        .environment(\.locale, Locale(identifier: "ar"))
        .environment(\.layoutDirection, .rightToLeft)
}

#Preview("English · IndoPak") {
    QuranReferencePreview(quran: .hafsIndoPak)
        .environment(\.locale, Locale(identifier: "en"))
        .environment(\.layoutDirection, .leftToRight)
}

#Preview("Arabic · IndoPak") {
    QuranReferencePreview(quran: .hafsIndoPak)
        .environment(\.locale, Locale(identifier: "ar"))
        .environment(\.layoutDirection, .rightToLeft)
}
