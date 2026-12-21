//
//  CommonAnalytics.swift
//
//
//  Created by Mohamed Afifi on 2023-06-19.
//

import Analytics

extension AnalyticsLibrary {
    public func openingQuran(from screen: Screen) {
        logEvent("OpeningQuranFrom", value: screen.rawValue)
    }
}
