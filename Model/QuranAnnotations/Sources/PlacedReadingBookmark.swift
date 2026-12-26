import Foundation
import QuranKit

/// A reading bookmark that has a place.
public struct PlacedReadingBookmark: Hashable, Sendable {
    // MARK: Lifecycle

    public init(id: String, slot: ReadingBookmarkSlot, place: ReadingBookmarkPlace, modifiedOn: Date, name: String? = nil) {
        self.id = id
        self.slot = slot
        self.place = place
        self.modifiedOn = modifiedOn
        self.name = name
    }

    public init?(_ bookmark: ReadingBookmark) {
        guard let place = bookmark.place else {
            return nil
        }
        self.init(
            id: bookmark.id,
            slot: bookmark.slot,
            place: place,
            modifiedOn: bookmark.modifiedOn,
            name: bookmark.name
        )
    }

    // MARK: Public

    public let id: String
    public let slot: ReadingBookmarkSlot
    public let place: ReadingBookmarkPlace
    public let modifiedOn: Date
    public let name: String?

    /// Orders bookmarks newest first, using their IDs to break ties consistently.
    public static func sortedByDate(_ bookmarks: [Self]) -> [Self] {
        bookmarks.sorted {
            if $0.modifiedOn != $1.modifiedOn {
                return $0.modifiedOn > $1.modifiedOn
            }
            return $0.id < $1.id
        }
    }

    /// The bookmarked ayah's sura, or every sura on the bookmarked page.
    public var suras: [Sura] {
        switch place {
        case .ayah(let ayah):
            [ayah.sura]
        case .page(let page):
            page.suras
        }
    }

    public func isAt(_ ayah: AyahNumber) -> Bool {
        switch place {
        case .ayah(let bookmarkedAyah):
            return bookmarkedAyah == ayah
        case .page:
            return false
        }
    }
}
