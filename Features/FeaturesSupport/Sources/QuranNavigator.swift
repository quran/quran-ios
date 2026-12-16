//
//  QuranNavigator.swift
//
//
//  Created by Mohamed Afifi on 2023-06-19.
//

import QuranAnnotations
import QuranKit

@MainActor
public protocol QuranNavigator: AnyObject {
    func navigateTo(page: Page, lastPage: LastPage?)
    func navigateTo(ayah: AyahNumber, lastPage: LastPage?)
    #if QURAN_SYNC
    /// Opens the Quran at `readingBookmark`, which the reader then offers first.
    func navigateTo(readingBookmark: PlacedReadingBookmark)
    #endif
}
