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
        logger.info("Analytics=ReaderBarReadingBookmark. Action: \(action.analyticsValue)")
        logEvent("ReaderBarReadingBookmark", value: action.analyticsValue)
    }

    /// From tapping the ribbon on the page itself.
    func readerPageReadingBookmark(_ action: ReadingBookmarkTargetAction) {
        logger.info("Analytics=ReaderPageReadingBookmark. Action: \(action.analyticsValue)")
        logEvent("ReaderPageReadingBookmark", value: action.analyticsValue)
    }

    func readerBarReadingBookmarksList(from source: ReaderBarReadingBookmarksListSource) {
        logger.info("Analytics=ReaderBarReadingBookmarksList. Source: \(source.rawValue)")
        logEvent("ReaderBarReadingBookmarksList", value: source.rawValue)
    }

    func readerReadingBookmarkAdded(at target: ReadingBookmarkTarget) {
        let value = switch target {
        case .pages: "Page"
        case .ayah: "Ayah"
        }
        logger.info("Analytics=ReaderReadingBookmarkAdded. Place: \(value)")
        logEvent("ReaderReadingBookmarkAdded", value: value)
    }

    func readerReadingBookmarkLimitReached() {
        logger.info("Analytics=ReaderReadingBookmarkLimitReached")
        logEvent("ReaderReadingBookmarkLimitReached", value: "true")
    }
}

private extension ReadingBookmarkTargetAction {
    var analyticsValue: String {
        switch self {
        case .setHere: "SetHere"
        case .moveHere: "MoveHere"
        case .clear: "Clear"
        }
    }
}
