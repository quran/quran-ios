#if QURAN_SYNC
//
//  AyahSetSortOrder.swift
//

import Foundation
import QuranKit

/// An ayah on an ayah set's page, and when it was highlighted or added to the collection.
struct AyahSetEntry: Hashable, Identifiable {
    let ayah: AyahNumber
    let date: Date

    var id: AyahNumber { ayah }
}

/// How an ayah set's page orders its ayahs.
enum AyahSetSortOrder: Int, CaseIterable {
    /// The most recently highlighted or added first.
    case newestFirst = 0
    /// As they appear in the Quran.
    case quranOrder = 1

    func sorted(_ entries: [AyahSetEntry]) -> [AyahSetEntry] {
        switch self {
        case .newestFirst:
            entries.sorted { lhs, rhs in
                lhs.date == rhs.date ? lhs.ayah < rhs.ayah : lhs.date > rhs.date
            }
        case .quranOrder:
            entries.sorted { $0.ayah < $1.ayah }
        }
    }
}
#endif
