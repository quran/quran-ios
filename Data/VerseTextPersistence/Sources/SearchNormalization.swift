//
//  SearchNormalization.swift
//
//
//  Created by Mohamed Afifi on 2026-12-06.
//

import Foundation

extension String {
    /// Keeps letters, numbers and single spaces, folding case and compatibility forms (ﷲ, ﬁ).
    /// Accents drop (Ḥ → h), but Arabic letters keep their hamza.
    /// Punctuation, symbols and control characters drop, joining their neighbors (Al-Lauh → allauh),
    /// unless they split words.
    func searchNormalized(keepingWildcards: Bool = false, splittingWordsAtPunctuation: Bool = false) -> String {
        var normalizer = SearchNormalizer(keepsWildcards: keepingWildcards, splitsWordsAtPunctuation: splittingWordsAtPunctuation)
        var run = String.UnicodeScalarView()
        var runIsArabic = false
        // Footnote markers separate words in search results.
        let text = contains("[[") || contains("]]")
            ? replacingOccurrences(of: "[[", with: " ").replacingOccurrences(of: "]]", with: " ")
            : self
        for scalar in text.unicodeScalars {
            if !scalar.isASCII, scalar.isArabic != runIsArabic {
                normalizer.append(run, arabic: runIsArabic)
                run.removeAll(keepingCapacity: true)
                runIsArabic = scalar.isArabic
            }
            run.append(scalar)
        }
        normalizer.append(run, arabic: runIsArabic)
        return String(normalizer.result).folding(options: .caseInsensitive, locale: nil)
    }
}

private struct SearchNormalizer {
    let keepsWildcards: Bool
    let splitsWordsAtPunctuation: Bool
    var result = String.UnicodeScalarView()
    private var needsSpace = false

    mutating func append(_ run: String.UnicodeScalarView, arabic: Bool) {
        let text = String(run)
        let normalized = arabic ? text.precomposedStringWithCompatibilityMapping : text.decomposedStringWithCompatibilityMapping
        for scalar in normalized.unicodeScalars {
            append(scalar)
        }
    }

    private mutating func append(_ scalar: Unicode.Scalar) {
        switch scalar.properties.generalCategory {
        case .spaceSeparator, .lineSeparator, .paragraphSeparator:
            needsSpace = !result.isEmpty
        case .uppercaseLetter, .lowercaseLetter, .titlecaseLetter, .modifierLetter, .otherLetter,
             .decimalNumber, .letterNumber, .otherNumber:
            if scalar != "\u{0640}" { // Tatweel
                appendKeepingSpace(scalar)
            }
        case .connectorPunctuation where keepsWildcards && scalar == "_":
            appendKeepingSpace(scalar)
        case .connectorPunctuation, .dashPunctuation, .openPunctuation, .closePunctuation, .initialPunctuation,
             .finalPunctuation, .otherPunctuation, .mathSymbol, .currencySymbol, .modifierSymbol, .otherSymbol, .control:
            if splitsWordsAtPunctuation {
                needsSpace = !result.isEmpty
            }
        default:
            break
        }
    }

    private mutating func appendKeepingSpace(_ scalar: Unicode.Scalar) {
        if needsSpace {
            result.append(" ")
            needsSpace = false
        }
        result.append(scalar)
    }
}

private extension Unicode.Scalar {
    var isArabic: Bool {
        switch value {
        case 0x0600 ... 0x06FF, 0x0750 ... 0x077F, 0x0870 ... 0x08FF, 0xFB50 ... 0xFDFF, 0xFE70 ... 0xFEFF:
            return true
        default:
            return false
        }
    }
}
