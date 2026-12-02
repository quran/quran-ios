#if QURAN_SYNC
//
//  AyahIndicator.swift
//

public enum AyahIndicator: Hashable, Sendable, Identifiable {
    case readingBookmark(ReadingBookmarkIndicator)
    case collection
    case note

    // MARK: Public

    /// Stays the same when a reading bookmark is renamed.
    public enum ID: Hashable, Sendable {
        case readingBookmark(ReadingBookmarkSlot)
        case collection
        case note
    }

    public var id: ID {
        switch self {
        case .readingBookmark(let bookmark): .readingBookmark(bookmark.slot)
        case .collection: .collection
        case .note: .note
        }
    }
}

/// A reading bookmark as the reader shows it: only its slot and name, so other changes, such as
/// its modification date, don't redraw it.
public struct ReadingBookmarkIndicator: Hashable, Sendable, Identifiable {
    // MARK: Lifecycle

    public init(_ slot: ReadingBookmarkSlot, name: String? = nil) {
        self.slot = slot
        self.name = name
    }

    public init(_ bookmark: PlacedReadingBookmark) {
        self.init(bookmark.slot, name: bookmark.name)
    }

    // MARK: Public

    public let slot: ReadingBookmarkSlot
    public let name: String?

    public var id: ReadingBookmarkSlot { slot }
}

#endif
