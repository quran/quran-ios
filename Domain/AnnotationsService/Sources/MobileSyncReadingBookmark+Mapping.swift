//
//  MobileSyncReadingBookmark+Mapping.swift
//

import MobileCore
import QuranAnnotations
import QuranKit

extension QuranAnnotations.ReadingBookmark {
    /// A place `quran` can't show leaves the bookmark without one, keeping its name.
    init(_ bookmark: MobileSyncReadingBookmark, quran: Quran) {
        self.init(
            id: bookmark.id,
            slot: ReadingBookmarkSlot(bookmark.slot),
            place: ReadingBookmarkPlace(bookmark.placement, quran: quran),
            modifiedOn: bookmark.lastUpdated,
            name: bookmark.name
        )
    }
}

extension MobileSyncReadingBookmark {
    init(_ bookmark: QuranAnnotations.ReadingBookmark) {
        self.init(
            id: bookmark.id,
            slot: bookmark.slot.mobileSyncSlot,
            placement: Placement(bookmark.place),
            name: bookmark.name,
            lastUpdated: bookmark.modifiedOn
        )
    }
}

extension ReadingBookmarkPlace {
    fileprivate init?(_ placement: MobileSyncReadingBookmark.Placement, quran: Quran) {
        switch placement {
        case let .ayah(sura, ayah):
            guard let ayah = AyahNumber(quran: quran, sura: sura, ayah: ayah) else {
                return nil
            }
            self = .ayah(ayah)
        case let .page(pageNumber, mushaf):
            // MobileSync maps pages into the mushaf they were read in.
            guard mushaf == quran.mobileSyncMushaf, let page = Page(quran: quran, pageNumber: pageNumber) else {
                return nil
            }
            self = .page(page)
        case .unplaced:
            return nil
        }
    }
}

extension MobileSyncReadingBookmark.Placement {
    fileprivate init(_ place: ReadingBookmarkPlace?) {
        self = switch place {
        case .ayah(let ayah):
            .ayah(sura: ayah.sura.suraNumber, ayah: ayah.ayah)
        case .page(let page):
            .page(page.pageNumber, mushaf: page.quran.mobileSyncMushaf)
        case nil:
            .unplaced
        }
    }
}

extension MobileSyncReadingBookmarkPlace {
    init(_ place: ReadingBookmarkPlace) {
        self = switch place {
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
