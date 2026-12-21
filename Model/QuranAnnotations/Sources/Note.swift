//
//  Note.swift
//  Quran
//
//  Created by Mohamed Afifi on 10/29/16.
//

import Foundation
import QuranKit

public struct Note: Equatable {
    // MARK: Lifecycle

    /// A note on Quran.com can cover several ranges, so `verses` need not be consecutive.
    ///
    /// - Precondition: `verses` isn't empty. Every note covers at least one verse, and `startAyah` and `endAyah`
    ///   rely on it; `MobileSyncNoteService` skips a synced note it can't map to verses.
    public init(id: String, text: String, verses: Set<AyahNumber>, modifiedDate: Date) {
        precondition(!verses.isEmpty, "A note needs at least one verse.")
        self.id = id
        self.text = text
        self.verses = verses.sorted()
        verseSet = verses
        self.modifiedDate = modifiedDate
    }

    // MARK: Public

    public let modifiedDate: Date
    /// The note's verses in order.
    public let verses: [AyahNumber]

    public var startAyah: AyahNumber {
        verses[0]
    }

    public var endAyah: AyahNumber {
        verses[verses.count - 1]
    }

    public func intersects(verses: [AyahNumber]) -> Bool {
        verses.contains { verseSet.contains($0) }
    }

    public let id: String
    public let text: String

    // MARK: Private

    private let verseSet: Set<AyahNumber>
}

extension Note: Identifiable, Sendable {}
