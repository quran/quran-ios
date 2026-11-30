//
//  MultipartText+LinePunctuation.swift
//

import SwiftUI

/// A part with the punctuation that follows it, which never starts the next line on its own.
struct PunctuatedPartView: View {
    let part: TextPart
    let punctuation: String
    let size: MultipartText.FontSize
    let wrapsReferences: Bool

    var body: some View {
        if #available(iOS 16.0, *) {
            ViewThatFits(in: .horizontal) {
                together
                // The part fits the line but its punctuation doesn't: the punctuation hangs past the line's end, as
                // in print, rather than starting the next line or breaking a word of the part.
                hanging
                if wrapsReferences {
                    // A reference too wide for the line wraps, and its last line ends with the punctuation.
                    HStack(alignment: .lastTextBaseline, spacing: 0) {
                        TextPartView(part: part, size: size, wrapsReferences: true)
                        punctuationText
                    }
                }
            }
        } else {
            together
        }
    }

    // MARK: Private

    private var together: some View {
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            TextPartView(part: part, size: size)
            punctuationText
        }
    }

    /// Takes only the part's width, so a wrapping layout fits it on the line the part fits.
    private var hanging: some View {
        TextPartView(part: part, size: size)
            .overlay(alignment: Alignment(horizontal: .trailing, vertical: .lastTextBaseline)) {
                punctuationText
                    .alignmentGuide(.trailing) { $0[.leading] }
            }
    }

    private var punctuationText: some View {
        PlainTextPartView(text: punctuation)
            .font(size.plainFont)
            .fixedSize()
    }
}

/// A part of a wrapping `MultipartText`, with the punctuation after it that mustn't start a line.
///
/// A localized format such as `"%1$@, %2$@"` puts its ", " in a part of its own between the arguments, so a wrapping
/// layout could move it to the next line on its own, as in "Al-Baqarah" over ", Page 42".
struct WrappingPart {
    let part: TextPart
    var trailingPunctuation: String?

    // MARK: Internal

    /// Moves the punctuation that starts a plain part, and the space after it, onto the part before it.
    static func keepingPunctuationWithPreviousPart(_ parts: [TextPart]) -> [WrappingPart] {
        var result: [WrappingPart] = []
        for part in parts {
            guard case .plain(let text) = part,
                  let (punctuation, rest) = splittingLeadingPunctuation(text),
                  // A format's empty leading part has no word to keep the punctuation with.
                  let previous = result.lastIndex(where: { !$0.isEmpty })
            else {
                result.append(WrappingPart(part: part))
                continue
            }
            if case .plain(let previousText) = result[previous].part, result[previous].trailingPunctuation == nil {
                // Plain text takes the punctuation in, so its own line breaking keeps the two together.
                result[previous] = WrappingPart(part: .plain(text: previousText + punctuation))
            } else {
                result[previous].trailingPunctuation = (result[previous].trailingPunctuation ?? "") + punctuation
            }
            if !rest.isEmpty {
                result.append(WrappingPart(part: .plain(text: rest)))
            }
        }
        return result
    }

    /// Splits the punctuation that can't start a line, such as the comma in ", Page 42", and the whitespace after
    /// it, off the start of `text`. Bidi controls, such as the isolates `String(format:)` can put around arguments,
    /// go with the punctuation. Text that doesn't start with such punctuation isn't split.
    static func splittingLeadingPunctuation(_ text: String) -> (punctuation: String, rest: String)? {
        var index = text.startIndex
        var hasPunctuation = false
        while index < text.endIndex {
            let character = text[index]
            if isLineEndingPunctuation(character) {
                hasPunctuation = true
            } else if !character.unicodeScalars.allSatisfy(bidiControls.contains) {
                break
            }
            index = text.index(after: index)
        }
        guard hasPunctuation else {
            return nil
        }
        while index < text.endIndex, text[index].isWhitespace {
            index = text.index(after: index)
        }
        return (String(text[..<index]), String(text[index...]))
    }

    // MARK: Private

    /// Commas, stops, and closing marks in Latin, Arabic, Persian, Urdu and CJK text.
    private static let lineEndingPunctuation: Set<Character> = [
        ",", ".", ";", ":", "!", "?", "…",
        "،", "؛", "؟", "۔",
        "、", "。", "，", "．", "；", "：", "！", "？",
    ]

    private static let bidiControls: Set<Unicode.Scalar> = [
        "\u{200E}", "\u{200F}", "\u{061C}", // LRM, RLM, ALM
        "\u{202A}", "\u{202B}", "\u{202C}", "\u{202D}", "\u{202E}", // embeddings and overrides
        "\u{2066}", "\u{2067}", "\u{2068}", "\u{2069}", // isolates
    ]

    private var isEmpty: Bool {
        if case .plain(let text) = part, text.isEmpty, trailingPunctuation == nil {
            return true
        }
        return false
    }

    private static func isLineEndingPunctuation(_ character: Character) -> Bool {
        if lineEndingPunctuation.contains(character) {
            return true
        }
        guard let scalar = character.unicodeScalars.first else {
            return false
        }
        switch scalar.properties.generalCategory {
        case .closePunctuation, .finalPunctuation: return true
        default: return false
        }
    }
}
