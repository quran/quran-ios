//
//  AnalyticsLibrary+AyahMenu.swift
//

import Analytics
import QuranKit
import UIKit
import VLogging

extension AnalyticsLibrary {
    func copyVerses(_ verses: [AyahNumber]) {
        logVersesEvent("AyahMenuCopyVersesNum", verses: verses)
    }

    func shareVerses(_ verses: [AyahNumber]) {
        logVersesEvent("AyahMenuShareVersesNum", verses: verses)
    }

    /// Logs where the user sent the shared ayahs: the share sheet's activity type, or "cancelled".
    public func ayahShareActivity(_ activityType: UIActivity.ActivityType?, completed: Bool) {
        let value = completed ? activityType?.rawValue ?? "unknown" : "cancelled"
        logger.info("Analytics=AyahMenuShareActivity. Activity: \(value)")
        logEvent("AyahMenuShareActivity", value: value)
    }

    private func logVersesEvent(_ name: String, verses: [AyahNumber]) {
        let versesDescription = verses.map(\.nonLocalizedDescription).joined(separator: ", ")
        logger.info("AnalyticsVerses=\(name). Verses: [\(versesDescription)]")
        logEvent(name, value: verses.count.description)
    }
}
