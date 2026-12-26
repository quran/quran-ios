//
//  AnalyticsLibrary+Bookmarks.swift
//

import Analytics
import VLogging

extension AnalyticsLibrary {
    func bookmarksReadingBookmarkAdded() {
        logger.info("Analytics=BookmarksReadingBookmarkAdded")
        logEvent("BookmarksReadingBookmarkAdded", value: "true")
    }

    func bookmarksReadingBookmarkLimitReached() {
        logger.info("Analytics=BookmarksReadingBookmarkLimitReached")
        logEvent("BookmarksReadingBookmarkLimitReached", value: "true")
    }
}
