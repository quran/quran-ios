//
//  ReadingBookmarkPlace+Title.swift
//

import QuranAnnotations

public extension ReadingBookmarkPlace {
    /// Like "Al-Baqarah 2:17" or "Al-Baqarah, Page 4".
    var title: MultipartText {
        switch self {
        case .ayah(let ayah):
            "\(ayah: ayah)"
        case .page(let page):
            "\(page: page)"
        }
    }
}
