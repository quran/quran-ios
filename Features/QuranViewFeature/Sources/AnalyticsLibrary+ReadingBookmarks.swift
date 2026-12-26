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
        // The value from when the button said Remove, so its reports continue.
        case .clear: "Remove"
        }
        logger.info("Analytics=ReaderBarReadingBookmark. Action: \(value)")
        logEvent("ReaderBarReadingBookmark", value: value)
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
