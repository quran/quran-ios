//
//  QuranContentStatePreferences.swift
//
//
//  Created by Mohamed Afifi on 2021-11-24.
//

import Preferences
import QuranText
import UIKit

public struct QuranContentStatePreferences {
    // MARK: Lifecycle

    private init() {}

    // MARK: Public

    public static let shared = QuranContentStatePreferences()

    @TransformedPreference(showQuranTranslationView, transformer: quranModeTransfomer)
    public var quranMode: QuranMode

    /// Whether the reader may show two pages side by side. Off by default on iPhone.
    /// Resolve it with `TwoPagesUtils.isEnabled(preference:windowSize:)`.
    @Preference(twoPagesEnabled)
    public var twoPagesEnabled: Bool

    @Preference(verticalScrollingEnabled)
    public var verticalScrollingEnabled: Bool

    @Preference(dimsOtherAyahs)
    public var dimsOtherAyahs: Bool

    @Preference(showLinePageDividers)
    public var showLinePageDividers: Bool

    @Preference(showLinePageSidelines)
    public var showLinePageSidelines: Bool

    @Preference(showArabicInTranslation)
    public var showArabicInTranslation: Bool

    @Preference(showFootnotesInTranslation)
    public var showFootnotesInTranslation: Bool

    #if QURAN_SYNC
    @TransformedPreference(ayahIndicatorVisibility, transformer: .rawRepresentable(defaultValue: .readingBookmark))
    public var ayahIndicatorVisibility: AyahIndicatorVisibility
    #endif

    // MARK: Private

    private static let showQuranTranslationView = PreferenceKey<Bool>(key: "showQuranTranslationView", defaultValue: false)
    // iPhone users rotate to zoom into one page. First read is on the main thread.
    private static let twoPagesEnabled = PreferenceKey<Bool>(key: "twoPagesEnabled", defaultValue: UIDevice.current.userInterfaceIdiom != .phone)
    private static let verticalScrollingEnabled = PreferenceKey<Bool>(key: "verticalScrollingEnabled", defaultValue: false)
    private static let dimsOtherAyahs = PreferenceKey<Bool>(key: "dimsOtherAyahs", defaultValue: false)
    private static let showLinePageDividers = PreferenceKey<Bool>(key: "showLinePageDividers", defaultValue: true)
    private static let showLinePageSidelines = PreferenceKey<Bool>(key: "showLinePageSidelines", defaultValue: true)
    private static let showArabicInTranslation = PreferenceKey<Bool>(key: "showArabicInTranslation", defaultValue: true)
    private static let showFootnotesInTranslation = PreferenceKey<Bool>(key: "showFootnotesInTranslation", defaultValue: false)
    #if QURAN_SYNC
    private static let ayahIndicatorVisibility = PreferenceKey<String>(key: "ayahIndicators", defaultValue: AyahIndicatorVisibility.readingBookmark.rawValue)
    #endif

    private static let quranModeTransfomer = PreferenceTransformer<Bool, QuranMode>(
        rawToValue: { $0 ? .translation : .arabic },
        valueToRaw: { $0 == .translation }
    )
}
