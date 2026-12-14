//
//  AnalyticsLibrary+AyahMenu.swift
//

import Analytics
import QuranKit
import VLogging

extension AnalyticsLibrary {
    func copyVerses(_ verses: [AyahNumber]) {
        logVersesEvent("AyahMenuCopyVersesNum", verses: verses)
    }

    func shareVerses(_ verses: [AyahNumber]) {
        logVersesEvent("AyahMenuShareVersesNum", verses: verses)
    }

    private func logVersesEvent(_ name: String, verses: [AyahNumber]) {
        let versesDescription = verses.map(\.nonLocalizedDescription).joined(separator: ", ")
        logger.info("AnalyticsVerses=\(name). Verses: [\(versesDescription)]")
        logEvent(name, value: verses.count.description)
    }
}
