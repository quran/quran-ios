//
//  QuranReferenceView+Punctuation.swift
//

import SwiftUI

/// The punctuation after a reference at accessibility text sizes, such as the comma in "Al-Baqarah, Page 42", which
/// the reference keeps on its last line.
extension QuranReferenceView {
    /// The narrowest line the reference and its punctuation need: its last word, coordinate or Arabic name, with
    /// the punctuation, laid out as on that line. A reference that doesn't wrap needs its whole line.
    @ViewBuilder var tail: some View {
        if !wrapsWhenNarrow {
            oneLine
        } else if let punctuated = punctuatedNameOnly {
            let lastWord = punctuated.name.split { $0.isWhitespace || $0 == "-" }.last.map(String.init) ?? punctuated.name
            joinedWithPunctuation(nameText(lastWord), punctuated.punctuation)
        } else if let coordinate = reference.coordinate(locale: locale) {
            endingWithPunctuation(coordinateText(coordinate))
        } else {
            labeled(endingWithPunctuation(arabicName))
        }
    }

    /// A name, with no Arabic name or coordinate, and the punctuation after it.
    var punctuatedNameOnly: (name: String, punctuation: String)? {
        guard let trailingPunctuation,
              let name = reference.localizedName(locale: locale),
              reference.coordinate(locale: locale) == nil,
              !reference.showsArabicName(locale: locale)
        else {
            return nil
        }
        return (name, trailingPunctuation)
    }

    /// `content` and the punctuation after it, on `content`'s only line.
    @ViewBuilder
    func endingWithPunctuation(_ content: some View) -> some View {
        if let trailingPunctuation {
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                content
                PlainTextPartView(text: trailingPunctuation)
                    .font(size.plainFont)
                    .fixedSize()
            }
        } else {
            content
        }
    }

    /// One text, so its line breaking ends the name's last line with the punctuation. The text it's in makes it
    /// wrap only where the name's last word fits a line with the punctuation, so it never breaks inside a word to
    /// keep them together.
    func nameJoinedWithPunctuation(_ name: String, _ punctuation: String) -> some View {
        joinedWithPunctuation(nameText(name), punctuation)
            .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: Private

    private func joinedWithPunctuation(_ text: Text, _ trailingPunctuation: String) -> some View {
        let end = trailingPunctuation.lastIndex { !$0.isWhitespace }.map { trailingPunctuation.index(after: $0) }
            ?? trailingPunctuation.startIndex
        let punctuation = String(trailingPunctuation[..<end])
        let space = String(trailingPunctuation[end...])
        return HStack(alignment: .lastTextBaseline, spacing: 0) {
            text + Text(punctuation).font(size.plainFont)
            if !space.isEmpty {
                // A right-to-left text leaves its trailing space out of its width, so the space is its own text.
                Text(space)
                    .font(size.plainFont)
                    .fixedSize()
            }
        }
    }
}
