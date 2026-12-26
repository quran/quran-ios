//
//  ReadingBookmarkInUseError+Localization.swift
//

import Foundation
import Localization
import QuranAnnotations

extension ReadingBookmarkInUseError: @retroactive LocalizedError {
    public var errorDescription: String? {
        l("bookmarks.reading.in-use")
    }
}
