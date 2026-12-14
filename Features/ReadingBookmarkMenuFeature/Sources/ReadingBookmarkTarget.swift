#if QURAN_SYNC
import Localization
import QuranAnnotations
import QuranKit

/// Where the reader sets, moves, or removes a reading bookmark.
public enum ReadingBookmarkTarget: Equatable {
    /// A page the bookmark is saved to, and every page on screen with it, like both pages of an iPad spread.
    case pages(Page, [Page])
    case ayah(AyahNumber)

    // MARK: Public

    /// Where a new bookmark is saved, or one that's elsewhere moves.
    public var placement: PlacedReadingBookmark.Placement {
        switch self {
        case .pages(let page, _):
            .page(page)
        case .ayah(let ayah):
            .ayah(ayah)
        }
    }

    /// The placements that count as "here": a bookmark on any of them is saved here, not moved.
    public var currentPlacements: [PlacedReadingBookmark.Placement] {
        switch self {
        case .pages(let page, let pages):
            ([page] + pages.filter { $0 != page }).map(PlacedReadingBookmark.Placement.page)
        case .ayah(let ayah):
            [.ayah(ayah)]
        }
    }

    public var quran: Quran {
        switch self {
        case .pages(let page, _):
            page.quran
        case .ayah(let ayah):
            ayah.quran
        }
    }
}

/// What acting on a reading bookmark does at a target: set it there, move it there, or remove it from there.
public enum ReadingBookmarkTargetAction: Equatable {
    case setHere
    case moveHere
    case remove

    // MARK: Lifecycle

    /// The action for a bookmark at `placement`, where `currentPlacements` count as "here".
    public init(_ placement: ReadingBookmark.Placement, currentPlacements: [PlacedReadingBookmark.Placement]) {
        switch placement {
        case .unplaced:
            self = .setHere
        case .ayah(let ayah):
            self = currentPlacements.contains(.ayah(ayah)) ? .remove : .moveHere
        case .page(let page):
            self = currentPlacements.contains(.page(page)) ? .remove : .moveHere
        }
    }

    public init(_ placement: ReadingBookmark.Placement, target: ReadingBookmarkTarget) {
        self.init(placement, currentPlacements: target.currentPlacements)
    }

    // MARK: Public

    /// The name the likely reading goes by in an action: its own, or "Reading Bookmark" when it has none.
    public static func likelyName(_ name: String?) -> String {
        name ?? l("ayah.menu.reading-bookmark.title")
    }

    /// The action naming the reading, like "Move Teal here" or "Remove Reading Bookmark".
    public func title(name: String) -> String {
        switch self {
        case .setHere:
            lFormat("bookmarks.reading.set-named-here", name)
        case .moveHere:
            lFormat("bookmarks.reading.move-named-here", name)
        case .remove:
            lFormat("bookmarks.reading.remove-named", name)
        }
    }
}
#endif
