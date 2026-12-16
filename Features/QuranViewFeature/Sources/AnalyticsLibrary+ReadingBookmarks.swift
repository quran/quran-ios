#if QURAN_SYNC
//
//  AnalyticsLibrary+ReadingBookmarks.swift
//

import Analytics
import FeaturesSupport
import VLogging

enum ReaderBarReadingBookmarksListSource: String {
    case chevron = "Chevron"
    /// Also the VoiceOver action.
    case longPress = "LongPress"
}

extension AnalyticsLibrary {
    func readerBarReadingBookmark(_ action: ReadingBookmarkTargetAction) {
        let value = switch action {
        case .setHere: "SetHere"
        case .moveHere: "MoveHere"
        case .remove: "Remove"
        }
        logger.info("Analytics=ReaderBarReadingBookmark. Action: \(value)")
        logEvent("ReaderBarReadingBookmark", value: value)
    }

    func readerBarReadingBookmarksList(from source: ReaderBarReadingBookmarksListSource) {
        logger.info("Analytics=ReaderBarReadingBookmarksList. Source: \(source.rawValue)")
        logEvent("ReaderBarReadingBookmarksList", value: source.rawValue)
    }
}
#endif
