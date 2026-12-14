#if QURAN_SYNC
//
//  AyahSetSortOrder.swift
//

import QuranKit

/// How an ayah set's page orders its ayahs.
enum AyahSetSortOrder: Int, CaseIterable {
    /// The most recently highlighted or added first.
    case newestFirst = 0
    /// As they appear in the Quran.
    case quranOrder = 1

    /// - Parameter entries: The ayahs, most recently highlighted or added first, as `AyahSetContent` keeps them.
    func sorted(_ entries: [AyahSetEntry]) -> [AyahSetEntry] {
        switch self {
        case .newestFirst:
            entries
        case .quranOrder:
            entries.sorted { $0.ayah < $1.ayah }
        }
    }
}
#endif
