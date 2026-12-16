#if QURAN_SYNC
//
//  AnalyticsLibrary+ReadingBookmarks.swift
//

import Analytics
import FeaturesSupport
import VLogging

/// How the reader bar opened the list of every reading bookmark.
enum ReaderBarReadingBookmarksListSource: String {
    /// The chevron in the reading bookmark button's popover.
    case chevron = "Chevron"
    /// The reading bookmark button's long press, or its VoiceOver action.
    case longPress = "LongPress"
}

extension AnalyticsLibrary {
    /// Logs what the reader bar's reading bookmark popover did to the likely reading.
    func readerBarReadingBookmark(_ action: ReadingBookmarkTargetAction) {
        let value = switch action {
        case .setHere: "SetHere"
        case .moveHere: "MoveHere"
        case .remove: "Remove"
        }
        logger.info("Analytics=ReaderBarReadingBookmark. Action: \(value)")
        logEvent("ReaderBarReadingBookmark", value: value)
    }

    /// Logs opening the list of every reading bookmark from the reader bar.
    func readerBarReadingBookmarksList(from source: ReaderBarReadingBookmarksListSource) {
        logger.info("Analytics=ReaderBarReadingBookmarksList. Source: \(source.rawValue)")
        logEvent("ReaderBarReadingBookmarksList", value: source.rawValue)
    }
}
#endif
