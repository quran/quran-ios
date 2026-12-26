//
//  SuggestedReadingBookmarkNames.swift
//

import AnnotationsService
import Foundation
import Localization

/// The names offered for a new reading bookmark. One is saved in the language it was picked in.
enum SuggestedReadingBookmarkNames {
    // MARK: Internal

    /// Those no bookmark uses yet.
    static func unused(in bookmarks: ReadingBookmarks, language: Language? = nil) -> [String] {
        let used = bookmarks.all.compactMap(\.name)
        return keys
            .map { l("bookmarks.reading.suggested-name.\($0)", language: language) }
            .filter { suggested in !used.contains { isSame(suggested, $0, language: language) } }
    }

    /// Ignores case and surrounding spaces.
    static func isSame(_ lhs: String, _ rhs: String, language: Language? = nil) -> Bool {
        let locale = language.map { Locale(identifier: $0.rawValue) } ?? .preferredLanguageLocale
        let names = [lhs, rhs].map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        return names[0].compare(names[1], options: .caseInsensitive, locale: locale) == .orderedSame
    }

    // MARK: Private

    private static let keys = ["memorization", "khatmah", "review", "listening", "tafsir"]
}
