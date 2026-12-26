//
//  MobileSyncReadingBookmark+Mapping.swift
//

import MobileCore
import QuranAnnotations
import QuranKit

extension QuranAnnotations.ReadingBookmark {
    /// A place `quran` can't show leaves the bookmark unplaced, with its name.
    init(_ bookmark: MobileSyncReadingBookmark, quran: Quran) {
        let placement: Placement? = switch bookmark.placement {
        case let .ayah(sura, ayah):
            AyahNumber(quran: quran, sura: sura, ayah: ayah).map { .ayah($0) }
        case let .page(pageNumber, mushaf):
            // MobileSync maps pages into the mushaf they were read in.
            mushaf == quran.mobileSyncMushaf ? Page(quran: quran, pageNumber: pageNumber).map { .page($0) } : nil
        case .unplaced:
            nil
        }
        self.init(
            id: bookmark.id,
            slot: ReadingBookmarkSlot(bookmark.slot),
            placement: placement ?? .unplaced,
            modifiedOn: bookmark.lastUpdated,
            name: bookmark.name
        )
    }
}

extension MobileSyncReadingBookmark {
    init(_ bookmark: QuranAnnotations.ReadingBookmark) {
        let placement: Placement = switch bookmark.placement {
        case .ayah(let ayah):
            .ayah(sura: ayah.sura.suraNumber, ayah: ayah.ayah)
        case .page(let page):
            .page(page.pageNumber, mushaf: page.quran.mobileSyncMushaf)
        case .unplaced:
            .unplaced
        }
        self.init(
            id: bookmark.id,
            slot: bookmark.slot.mobileSyncSlot,
            placement: placement,
            name: bookmark.name,
            lastUpdated: bookmark.modifiedOn
        )
    }
}

extension MobileSyncReadingBookmarkPlace {
    init(_ placement: PlacedReadingBookmark.Placement) {
        self = switch placement {
        case .ayah(let ayah):
            .ayah(sura: ayah.sura.suraNumber, ayah: ayah.ayah)
        case .page(let page):
            .page(page.pageNumber, mushaf: page.quran.mobileSyncMushaf)
        }
    }
}

extension Quran {
    /// The page layout MobileSync sets and reads this Quran's page bookmarks in. Every reading shares one of
    /// these layouts, and IndoPak's page numbers, 2...611, are already the ones MobileSync expects.
    var mobileSyncMushaf: MobileSyncMushaf {
        switch pageMushaf {
        case .madani1405: .madani1405
        case .madani1440: .madani1440
        case .indoPak: .indopak15Lines
        }
    }
}

extension QuranAnnotations.ReadingBookmarkSlot {
    init(_ slot: MobileSyncReadingBookmarkSlot) {
        switch slot {
        case .teal: self = .teal
        case .orange: self = .orange
        case .red: self = .red
        }
    }

    var mobileSyncSlot: MobileSyncReadingBookmarkSlot {
        switch self {
        case .teal: .teal
        case .orange: .orange
        case .red: .red
        }
    }
}
