//
//  QuranInput.swift
//  Quran
//
//  Created by Afifi, Mohamed on 9/2/19.
//  Copyright © 2019 Quran.com. All rights reserved.
//

import QuranAnnotations
import QuranKit

public struct QuranInput {
    // MARK: Lifecycle

    public init(initialPage: Page, lastPage: LastPage?, navigationAyah: AyahNumber?) {
        self.initialPage = initialPage
        self.lastPage = lastPage
        self.navigationAyah = navigationAyah
    }

    /// Opens the Quran at a reading bookmark, which becomes the reading the reader offers first.
    public init(readingBookmark: PlacedReadingBookmark) {
        switch readingBookmark.placement {
        case .ayah(let ayah):
            self.init(initialPage: ayah.page, lastPage: nil, navigationAyah: ayah)
        case .page(let page):
            self.init(initialPage: page, lastPage: nil, navigationAyah: nil)
        }
        openedReadingBookmark = readingBookmark.slot
    }

    // MARK: Public

    public let initialPage: Page
    public let lastPage: LastPage?
    public let navigationAyah: AyahNumber?
    /// The reading bookmark the Quran opened from, or nil when it opened from anywhere else.
    public private(set) var openedReadingBookmark: ReadingBookmarkSlot?

    /// The ayah the Quran opened at, or the page when it didn't open at an ayah.
    public var openedPlacement: PlacedReadingBookmark.Placement {
        navigationAyah.map { .ayah($0) } ?? .page(initialPage)
    }
}
