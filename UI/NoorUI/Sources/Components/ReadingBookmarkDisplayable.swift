import Foundation
import Localization
import QuranAnnotations

public protocol ReadingBookmarkDisplayable {
    var slot: ReadingBookmarkSlot { get }
    var name: String? { get }
}

public extension ReadingBookmarkDisplayable {
    var displayName: String {
        customName ?? slot.displayName
    }
}

extension ReadingBookmarkDisplayable {
    var customName: String? {
        guard let name, !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return nil
        }
        return name
    }

    var accessibilityDescription: String {
        guard let customName else { return slot.displayName }
        return lFormat("ayah.indicator.reading-bookmark", l("ayah.menu.reading-bookmark.title"), customName)
    }
}

extension ReadingBookmark: ReadingBookmarkDisplayable { }
extension PlacedReadingBookmark: ReadingBookmarkDisplayable { }
extension ReadingBookmarkIndicator: ReadingBookmarkDisplayable { }
