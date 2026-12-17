#if QURAN_SYNC
import Localization
import NoorUI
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

public enum ReadingBookmarkTargetAction: Equatable {
    case setHere
    case moveHere
    case remove

    // MARK: Lifecycle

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

    /// The action naming the reading as `naming` says, like "Move Teal Here" or "Remove Reading Bookmark".
    public func title(for bookmark: some ReadingBookmarkDisplayable, naming: ReadingBookmarkNaming) -> String {
        switch naming {
        case .likely:
            guard let name = bookmark.name else {
                return unnamedLikelyTitle
            }
            return title(name: name)
        case .distinct:
            return title(name: bookmark.displayName)
        }
    }

    /// The action alone, like "Move here", where something beside it says which reading it acts on.
    public var shortTitle: String {
        switch self {
        case .setHere:
            l("bookmarks.reading.set-here")
        case .moveHere:
            l("bookmarks.reading.move-here")
        case .remove:
            l("button.remove")
        }
    }

    // MARK: Private

    /// Says "Reading Bookmark" rather than the color, which reads oddly when the reading is offered on its own.
    private var unnamedLikelyTitle: String {
        switch self {
        case .setHere:
            l("bookmarks.reading.likely.set-here")
        case .moveHere:
            l("bookmarks.reading.likely.move-here")
        case .remove:
            l("bookmarks.reading.likely.remove")
        }
    }

    private func title(name: String) -> String {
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

public extension [ReadingBookmark] {
    /// `slot`'s bookmark, or an unplaced one without a name when `slot` is missing.
    func readingBookmark(in slot: ReadingBookmarkSlot) -> ReadingBookmark {
        first { $0.slot == slot } ?? ReadingBookmark(id: "", slot: slot, placement: .unplaced, modifiedOn: .distantPast)
    }
}

/// How an action names the reading it acts on. Its toast names the reading the same way.
public enum ReadingBookmarkNaming {
    /// The likely reading, offered on its own: its name, or "Reading Bookmark" when it has none.
    case likely
    /// A reading offered beside the others: its name, or its color when it has none.
    case distinct

    // MARK: Public

    /// The name a toast about `bookmark` gives it, or nil to call it a reading bookmark.
    public func toastName(of bookmark: some ReadingBookmarkDisplayable) -> String? {
        switch self {
        case .likely:
            bookmark.name
        case .distinct:
            bookmark.displayName
        }
    }
}
#endif
