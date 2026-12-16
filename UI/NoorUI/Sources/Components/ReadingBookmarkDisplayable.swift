#if QURAN_SYNC
import Localization
import QuranAnnotations

public protocol ReadingBookmarkDisplayable {
    var slot: ReadingBookmarkSlot { get }
    var name: String? { get }
}

public extension ReadingBookmarkDisplayable {
    var displayName: String {
        name ?? slot.displayName
    }
}

extension ReadingBookmarkDisplayable {
    /// Which reading bookmark, for VoiceOver, like "Reading Bookmark: Teal".
    var accessibilityDescription: String {
        lFormat("ayah.indicator.reading-bookmark", l("ayah.menu.reading-bookmark.title"), displayName)
    }
}

extension ReadingBookmark: ReadingBookmarkDisplayable { }
extension PlacedReadingBookmark: ReadingBookmarkDisplayable { }
extension ReadingBookmarkIndicator: ReadingBookmarkDisplayable { }

#endif
