//
//  ReadingBookmarkAnalytics.swift
//

import Analytics
import VLogging

public enum ReadingBookmarkDeletionSource: String {
    case reader = "Reader"
    case bookmarks = "Bookmarks"
}

extension AnalyticsLibrary {
    public func readingBookmarkDeleted(from source: ReadingBookmarkDeletionSource) {
        logger.info("Analytics=ReadingBookmarkDeleted. Source: \(source.rawValue)")
        logEvent("ReadingBookmarkDeleted", value: source.rawValue)
    }
}
