//
//  ReadingBookmark.swift
//

import Foundation
import QuranKit

/// In the order they're shown, the same as `ReadingBookmarks.all`.
public enum ReadingBookmarkSlot: CaseIterable, Sendable {
    case teal
    case red
    case orange
}

public enum ReadingBookmarkPlace: Hashable, Sendable {
    case ayah(AyahNumber)
    case page(Page)
}

public struct ReadingBookmark: Equatable, Sendable {
    // MARK: Lifecycle

    public init(id: String, slot: ReadingBookmarkSlot, place: ReadingBookmarkPlace?, modifiedOn: Date, name: String? = nil) {
        self.id = id
        self.slot = slot
        self.place = place
        self.modifiedOn = modifiedOn
        self.name = name
    }

    public init(_ bookmark: PlacedReadingBookmark) {
        self.init(
            id: bookmark.id,
            slot: bookmark.slot,
            place: bookmark.place,
            modifiedOn: bookmark.modifiedOn,
            name: bookmark.name
        )
    }

    // MARK: Public

    public let id: String
    public let slot: ReadingBookmarkSlot
    /// Nil when it isn't set anywhere.
    public let place: ReadingBookmarkPlace?
    public let modifiedOn: Date
    public let name: String?

    /// Whether it has a name or a place, so there's something to clear or delete.
    public var isInUse: Bool {
        name != nil || place != nil
    }
}

/// Adding a reading bookmark in a slot that already has a name or a place.
public struct ReadingBookmarkInUseError: Error, Equatable, Sendable {
    // MARK: Lifecycle

    public init(slot: ReadingBookmarkSlot) {
        self.slot = slot
    }

    // MARK: Public

    public let slot: ReadingBookmarkSlot
}
