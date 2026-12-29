//
//  MultipartText+UIKit.swift
//

import Foundation
import Localization
import QuranText
import SwiftUI
import UIKit

extension MultipartText {
    public func attributedString(ofSize size: FontSize) -> NSAttributedString {
        attributedString(ofSize: size, locale: .preferredLanguageLocale)
    }

    func attributedString(ofSize size: FontSize, locale: Locale) -> NSAttributedString {
        let result = NSMutableAttributedString()
        // A decorated sura name is a private-use character, which reads left to right, and the coordinates are
        // isolated left to right, so a label would lay the text out left to right. A leading right-to-left mark
        // keeps the paragraph right to left without overriding a label's alignment, as a paragraph style would.
        if locale.isRightToLeft {
            result.append(NSAttributedString(string: "\u{200F}", attributes: [.font: size.plainUIFont]))
        }
        for part in parts {
            result.append(part.attributedString(ofSize: size, locale: locale))
        }
        return result
    }

    /// The text at `size`, stopping its growth at `maximumContentSizeCategory`, for titles in bars that don't grow
    /// with the text, like the system's navigation titles.
    ///
    /// - Parameter traits: The traits whose text size the text follows, or `nil` for the current text size.
    public func attributedString(
        ofSize size: FontSize,
        maximumContentSizeCategory: UIContentSizeCategory,
        compatibleWith traits: UITraitCollection? = nil
    ) -> NSAttributedString {
        Self.cappingFontSizes(
            of: attributedString(ofSize: size),
            textStyle: size.uiTextStyle,
            currentPointSize: size.plainUIFont.pointSize,
            maximumContentSizeCategory: maximumContentSizeCategory,
            compatibleWith: traits
        )
    }

    /// Scales every run alike, to keep the sura font's proportions to the text around it.
    static func cappingFontSizes(
        of text: NSAttributedString,
        textStyle: UIFont.TextStyle,
        currentPointSize: CGFloat,
        maximumContentSizeCategory: UIContentSizeCategory,
        compatibleWith traits: UITraitCollection? = nil
    ) -> NSAttributedString {
        let maximumPointSize = UIFont.preferredFont(
            forTextStyle: textStyle,
            compatibleWith: UITraitCollection(preferredContentSizeCategory: maximumContentSizeCategory)
        ).pointSize
        let pointSize = traits.map { UIFont.preferredFont(forTextStyle: textStyle, compatibleWith: $0).pointSize }
            ?? currentPointSize
        let scale = min(pointSize, maximumPointSize) / currentPointSize
        guard scale != 1 else {
            return text
        }
        let result = NSMutableAttributedString(attributedString: text)
        result.enumerateAttribute(.font, in: NSRange(location: 0, length: result.length)) { value, range, _ in
            if let font = value as? UIFont {
                result.addAttribute(.font, value: font.withSize(font.pointSize * scale), range: range)
            }
        }
        return result
    }
}

private extension TextPart {
    func attributedString(ofSize size: MultipartText.FontSize, locale: Locale) -> NSAttributedString {
        switch self {
        case .plain(let text):
            NSAttributedString(string: text, attributes: [.font: size.plainUIFont])
        case .highlighting(let text, let ranges, _):
            highlightedAttributedString(text: text, ranges: ranges, size: size)
        case .sura(let sura, let emphasizesSura, let nameStyle):
            QuranReference.sura(sura, nameStyle: nameStyle).attributedString(size: size, locale: locale, emphasizesSura: emphasizesSura)
        case .ayah(let ayah, let emphasizesSura, let nameStyle):
            QuranReference.ayah(ayah, nameStyle: nameStyle).attributedString(
                size: size,
                locale: locale,
                emphasizesSura: emphasizesSura
            )
        case .suras(let suras, let nameStyle):
            suras.enumerated().reduce(into: NSMutableAttributedString()) { result, element in
                if element.offset > 0 {
                    result.append(NSAttributedString(string: SuraNamesView.separator, attributes: [.font: size.plainUIFont]))
                }
                result.append(QuranReference.sura(element.element, nameStyle: nameStyle).attributedString(size: size, locale: locale))
            }
        case .ayahs(let ayahs, let nameStyle):
            QuranReference.ayahs(ayahs, nameStyle: nameStyle).attributedString(size: size, locale: locale)
        case .accessibilityLabeled(let parts, _), .unbreakable(let parts):
            parts.reduce(into: NSMutableAttributedString()) { result, part in
                result.append(part.attributedString(ofSize: size, locale: locale))
            }
        case .quran(let text, let quranFont, let color, _, let highlighting):
            highlightedQuranAttributedString(
                text: text,
                quranFont: quranFont,
                ranges: highlighting,
                color: color,
                size: size
            )
        }
    }

    func highlightedAttributedString(
        text: String,
        ranges: [HighlightingRange],
        size: MultipartText.FontSize
    ) -> NSAttributedString {
        let result = NSMutableAttributedString(string: text, attributes: [.font: size.plainUIFont])
        for highlight in ranges {
            let range = NSRange(highlight.range, in: text)
            if let foregroundColor = highlight.foregroundColor {
                result.addAttribute(.foregroundColor, value: UIColor(foregroundColor), range: range)
            }
            if highlight.fontWeight != nil {
                result.addAttribute(.font, value: size.plainUIFont(emphasized: true), range: range)
            }
        }
        return result
    }

    func highlightedQuranAttributedString(
        text: QuranText,
        quranFont: QuranFont,
        ranges: [HighlightingRange],
        color: Color,
        size: MultipartText.FontSize
    ) -> NSAttributedString {
        let result = NSMutableAttributedString(string: text.text, attributes: [
            .backgroundColor: UIColor(color),
            .font: size.quranUIFont(quranFont),
        ])
        for highlight in ranges {
            let range = NSRange(highlight.range, in: text.text)
            if let foregroundColor = highlight.foregroundColor {
                result.addAttribute(.foregroundColor, value: UIColor(foregroundColor), range: range)
            }
            if highlight.fontWeight != nil {
                result.addAttribute(.font, value: size.quranUIFont(quranFont, emphasized: true), range: range)
            }
        }
        if quranFont == .indoPak {
            for markerRange in text.ayahMarkerRanges {
                result.addAttribute(
                    .font,
                    value: size.quranUIFont(.uthmanicHafs),
                    range: NSRange(markerRange, in: text.text)
                )
            }
        }
        return result
    }
}
