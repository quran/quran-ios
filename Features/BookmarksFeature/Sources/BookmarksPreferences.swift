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

    /// How highlight color and collection pages order their ayahs.
    @TransformedPreference(ayahSetSortOrderKey, transformer: .rawRepresentable(defaultValue: .newestFirst))
    var ayahSetSortOrder: AyahSetSortOrder

    static func reset() {
        Preferences.shared.removeValueForKey(oldPageBookmarksTipDismissedKey)
        Preferences.shared.removeValueForKey(ayahSetSortOrderKey)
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

    private static let ayahSetSortOrderKey = PreferenceKey<Int>(
        key: "com.quran.bookmarks.ayah-set-sort-order",
        defaultValue: AyahSetSortOrder.newestFirst.rawValue
    )
}
#endif
