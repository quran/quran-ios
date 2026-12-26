import Localization
import NoorUI
import QuranAnnotations
import QuranKit

/// Where the reader sets, moves, or clears a reading bookmark.
public enum ReadingBookmarkTarget: Equatable {
    /// A page the bookmark is saved to, and every page on screen with it, like both pages of an iPad spread.
    case pages(Page, [Page])
    case ayah(AyahNumber)

    // MARK: Public

    /// Where a new bookmark is saved, or one that's elsewhere moves.
    public var place: ReadingBookmarkPlace {
        switch self {
        case .pages(let page, _):
            .page(page)
        case .ayah(let ayah):
            .ayah(ayah)
        }
    }

    /// The places that count as "here": a bookmark on any of them is saved here, not moved.
    public var currentPlaces: [ReadingBookmarkPlace] {
        switch self {
        case .pages(let page, let pages):
            ([page] + pages.filter { $0 != page }).map(ReadingBookmarkPlace.page)
        case .ayah(let ayah):
            [.ayah(ayah)]
        }
    }

    /// The ayah to mark another way: for pages, the first on the page.
    public var ayah: AyahNumber {
        switch self {
        case .pages(let page, _):
            page.firstVerse
        case .ayah(let ayah):
            ayah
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
    case clear

    // MARK: Lifecycle

    public init(_ place: ReadingBookmarkPlace?, currentPlaces: [ReadingBookmarkPlace]) {
        if let place {
            self = currentPlaces.contains(place) ? .clear : .moveHere
        } else {
            self = .setHere
        }
    }

    public init(_ place: ReadingBookmarkPlace?, target: ReadingBookmarkTarget) {
        self.init(place, currentPlaces: target.currentPlaces)
    }

    // MARK: Public

    /// The action naming the reading, by its color when it has no name, like "Move Teal Here".
    public func title(for bookmark: some ReadingBookmarkDisplayable) -> String {
        let name = bookmark.displayName
        return switch self {
        case .setHere:
            lFormat("bookmarks.reading.set-named-here", name)
        case .moveHere:
            lFormat("bookmarks.reading.move-named-here", name)
        case .clear:
            lFormat("bookmarks.reading.clear-named", name)
        }
    }

    /// The action alone, like "Move here", where something beside it says which reading it acts on.
    public var shortTitle: String {
        switch self {
        case .setHere:
            l("bookmarks.reading.set-here")
        case .moveHere:
            l("bookmarks.reading.move-here")
        case .clear:
            l("bookmarks.reading.clear")
        }
    }

    /// What a tap does, for VoiceOver, where the label doesn't say it.
    public var accessibilityHint: String {
        switch self {
        case .setHere:
            l("bookmarks.reading.set-here.hint")
        case .moveHere:
            l("bookmarks.reading.move-here.hint")
        case .clear:
            l("bookmarks.reading.clear.hint")
        }
    }
}

/// How the toast after an action names the reading it changed.
public enum ReadingBookmarkNaming {
    /// The likely reading, offered on its own: its name, or "Reading bookmark" when it has none.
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
