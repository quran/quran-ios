//
//  VerseOverlays.swift
//  Quran
//
//  Created by Mohamed Afifi on 4/2/17.
//

import QuranKit

public struct VerseOverlays: Equatable {
    // MARK: Lifecycle

    public init() { }

    // MARK: Public

    public var playingVerses: [AyahNumber] = []
    public var selectedVerses: [AyahNumber] = []
    /// The verse content scrolls to after navigation; content clears it once it has scrolled there.
    public var navigationTarget: AyahNumber?
    /// The verse briefly painted after navigation. Visual only; it never requests scrolling.
    public var navigationHighlight: AyahNumber?
    public var colorHighlights: [AyahNumber: HighlightColor] = [:]
    public var notedVerses: Set<AyahNumber> = []
    public var dimsOtherAyahs = false
    public var collectionVerses: Set<AyahNumber> = []
    public var readingBookmarks: [PlacedReadingBookmark] = []
    /// The placed reading bookmark when no other is in use or was just cleared.
    public var onlyReadingBookmark: ReadingBookmarkSlot?

    public var pointedWord: Word?

    /// The playing, selected, navigation-highlighted and word-pointed verses. `nil` when the option is off or no audio plays.
    public var undimmedVerses: Set<AyahNumber>? {
        guard dimsOtherAyahs, !playingVerses.isEmpty else {
            return nil
        }
        var verses = Set(playingVerses).union(selectedVerses)
        if let navigationHighlight {
            verses.insert(navigationHighlight)
        }
        if let pointedWord {
            verses.insert(pointedWord.verse)
        }
        return verses
    }

    /// `undimmedVerses` on `page`; an empty set dims the whole page.
    public func undimmedVerses(on page: Page) -> Set<AyahNumber>? {
        undimmedVerses?.filter { $0.mayBeOn(page) }
    }
}

extension VerseOverlays {
    /// Filters overlays for rendering one page. Dimming is off in the copy, since it can't tell
    /// whether audio plays on another page; use `undimmedVerses(on:)` on the full overlays.
    public func restricted(to page: Page) -> Self {
        var overlays = self
        overlays.playingVerses = playingVerses.filter { $0.mayBeOn(page) }
        overlays.dimsOtherAyahs = false
        overlays.selectedVerses = selectedVerses.filter { $0.mayBeOn(page) }
        overlays.navigationTarget = navigationTarget.flatMap { $0.mayBeOn(page) ? $0 : nil }
        overlays.navigationHighlight = navigationHighlight.flatMap { $0.mayBeOn(page) ? $0 : nil }
        overlays.colorHighlights = colorHighlights.filter { $0.key.mayBeOn(page) }
        overlays.notedVerses = notedVerses.filter { $0.mayBeOn(page) }
        overlays.pointedWord = pointedWord.flatMap { $0.verse.mayBeOn(page) ? $0 : nil }
        overlays.collectionVerses = collectionVerses.filter { $0.mayBeOn(page) }
        overlays.readingBookmarks = readingBookmarks.filter { bookmark in
            switch bookmark.place {
            case .ayah(let ayah): ayah.mayBeOn(page)
            case .page(let bookmarkedPage): bookmarkedPage == page
            }
        }
        return overlays
    }

    /// Every indicator on `verse`, which the translation view shows.
    public func indicators(for verse: AyahNumber) -> Set<AyahIndicator> {
        var indicators: Set<AyahIndicator> = []
        if notedVerses.contains(verse) {
            indicators.insert(.note)
        }
        if collectionVerses.contains(verse) {
            indicators.insert(.collection)
        }
        for bookmark in Self.ordered(readingBookmarks.filter { $0.isAt(verse) }) {
            indicators.insert(.readingBookmark(bookmark))
        }
        return indicators
    }

    /// The reading bookmarks on each bookmarked ayah, in `ReadingBookmarkSlot.allCases` order.
    public var readingBookmarksByVerse: [AyahNumber: [ReadingBookmarkIndicator]] {
        var bookmarksByVerse: [AyahNumber: [PlacedReadingBookmark]] = [:]
        for bookmark in readingBookmarks {
            if case .ayah(let ayah) = bookmark.place {
                bookmarksByVerse[ayah, default: []].append(bookmark)
            }
        }
        return bookmarksByVerse.mapValues(Self.ordered)
    }

    /// The reading bookmarks placed on `page` itself, in `ReadingBookmarkSlot.allCases` order.
    public func pageReadingBookmarks(on page: Page) -> [ReadingBookmarkIndicator] {
        Self.ordered(readingBookmarks.filter { $0.place == .page(page) })
    }

    /// The bookmark a tap on `page`'s ribbon clears at once, or nil when the tap opens the list of them.
    public func readingBookmarkClearedByTap(on page: Page) -> PlacedReadingBookmark? {
        readingBookmarks.first { $0.slot == onlyReadingBookmark && $0.place == .page(page) }
    }

    /// One bookmark per slot, in `ReadingBookmarkSlot.allCases` order.
    private static func ordered(_ bookmarks: [PlacedReadingBookmark]) -> [ReadingBookmarkIndicator] {
        ReadingBookmarkSlot.allCases.compactMap { slot in
            bookmarks.first { $0.slot == slot }.map { ReadingBookmarkIndicator($0) }
        }
    }

    public func needsScrolling(comparingTo oldValue: Self) -> Bool {
        if oldValue.playingVerses != playingVerses {
            return true
        }
        // Only a new target scrolls; clearing a consumed target must not.
        if navigationTarget != nil, oldValue.navigationTarget != navigationTarget {
            return true
        }
        return false
    }

    public func firstScrollingVerse() -> AyahNumber? {
        if let firstPlayingVerse = playingVerses.first {
            return firstPlayingVerse
        }
        return navigationTarget
    }

    public func verseToScrollTo(comparingTo oldValue: Self) -> AyahNumber? {
        func verseToScrollToIfChanged(_ keyPath: KeyPath<Self, [AyahNumber]>) -> AyahNumber? {
            let ayahToScrollTo = self[keyPath: keyPath].last
            if self[keyPath: keyPath] != oldValue[keyPath: keyPath] {
                if let ayah = ayahToScrollTo {
                    return ayah
                }
            }
            return nil
        }

        return verseToScrollToIfChanged(\.selectedVerses) ?? verseToScrollToIfChanged(\.playingVerses)
    }
}

private extension AyahNumber {
    /// Whether the ayah may have words on `page`. In IndoPak, 6:73 starts on one page and ends on the next.
    /// A page doesn't know that, so this includes the last ayah of the page before. Nothing draws it on a page without it.
    func mayBeOn(_ page: Page) -> Bool {
        self.page == page || self == page.previous?.lastVerse
    }
}
