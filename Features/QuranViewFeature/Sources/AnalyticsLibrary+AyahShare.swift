//
//  AnalyticsLibrary+AyahShare.swift
//

import Analytics
import UIKit
import VLogging

extension AnalyticsLibrary {
    /// Logs where the user sent the shared ayahs: the share sheet's activity type, or "cancelled".
    func ayahShareActivity(_ activityType: UIActivity.ActivityType?, completed: Bool) {
        let value = completed ? activityType?.rawValue ?? "unknown" : "cancelled"
        logger.info("Analytics=AyahMenuShareActivity. Activity: \(value)")
        logEvent("AyahMenuShareActivity", value: value)
    }
}
