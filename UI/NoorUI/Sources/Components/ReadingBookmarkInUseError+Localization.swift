//
//  ReadingBookmarkInUseError+Localization.swift
//

import Foundation
import Localization
import QuranAnnotations

/// The message the error alert shows.
extension ReadingBookmarkInUseError: @retroactive LocalizedError {
    public var errorDescription: String? {
        l("bookmarks.reading.in-use")
    }
}
