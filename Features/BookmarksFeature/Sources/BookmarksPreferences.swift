#if QURAN_SYNC
//
//  BookmarksPreferences.swift
//

import Preferences

struct BookmarksPreferences {
    // MARK: Lifecycle

    private init() {}

    // MARK: Internal

    static let shared = BookmarksPreferences()

    @Preference(collectionsIntroRetired)
    var isCollectionsIntroRetired: Bool

    /// Whether the user retired the "Your page bookmarks are here" card.
    @Preference(oldPageBookmarksTipDismissedKey)
    var isOldPageBookmarksTipDismissed: Bool

    /// How a highlight color's page orders its ayahs.
    @TransformedPreference(highlightsSortOrderKey, transformer: .rawRepresentable(defaultValue: .newestFirst))
    var highlightsSortOrder: AyahSetSortOrder

    /// How a collection's page orders its ayahs.
    @TransformedPreference(collectionSortOrderKey, transformer: .rawRepresentable(defaultValue: .quranOrder))
    var collectionSortOrder: AyahSetSortOrder

    static func reset() {
        Preferences.shared.removeValueForKey(oldPageBookmarksTipDismissedKey)
        Preferences.shared.removeValueForKey(highlightsSortOrderKey)
        Preferences.shared.removeValueForKey(collectionSortOrderKey)
    }

    // MARK: Private

    private static let collectionsIntroRetired = PreferenceKey<Bool>(
        key: "com.quran.bookmarks.collections-intro-retired",
        defaultValue: false
    )

    private static let oldPageBookmarksTipDismissedKey = PreferenceKey<Bool>(
        key: "com.quran.bookmarks.old-page-bookmarks-tip-dismissed",
        defaultValue: false
    )

    private static let highlightsSortOrderKey = PreferenceKey<Int>(
        key: "com.quran.bookmarks.highlights-sort-order",
        defaultValue: AyahSetSortOrder.newestFirst.rawValue
    )

    private static let collectionSortOrderKey = PreferenceKey<Int>(
        key: "com.quran.bookmarks.collection-sort-order",
        defaultValue: AyahSetSortOrder.quranOrder.rawValue
    )
}
#endif
