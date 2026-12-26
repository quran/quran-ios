//
//  ReadingBookmark.swift
//

import Foundation
import QuranKit

public enum ReadingBookmarkSlot: CaseIterable, Sendable {
    case teal
    case orange
    case red
}

public struct ReadingBookmark: Equatable, Sendable {
    // MARK: Lifecycle

    public init(id: String, slot: ReadingBookmarkSlot, placement: Placement, modifiedOn: Date, name: String? = nil) {
        self.id = id
        self.slot = slot
        self.placement = placement
        self.modifiedOn = modifiedOn
        self.name = name
    }

    public init(_ bookmark: PlacedReadingBookmark) {
        let placement: Placement = switch bookmark.placement {
        case .ayah(let ayah):
            .ayah(ayah)
        case .page(let page):
            .page(page)
        }
        self.init(
            id: bookmark.id,
            slot: bookmark.slot,
            placement: placement,
            modifiedOn: bookmark.modifiedOn,
            name: bookmark.name
        )
    }

    // MARK: Public

    public enum Placement: Equatable, Sendable {
        case unplaced
        case ayah(AyahNumber)
        case page(Page)
    }

    public let id: String
    public let slot: ReadingBookmarkSlot
    public let placement: Placement
    public let modifiedOn: Date
    public let name: String?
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
