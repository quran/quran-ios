import QuranKit
import XCTest
@testable import QuranAnnotations

final class VerseOverlaysIndicatorTests: XCTestCase {
    func test_restricted_keepsCollectionsAndBothBookmarkPlacementsOnThePage() {
        let page = Quran.hafsMadani1405.pages[0]
        let otherPage = Quran.hafsMadani1405.pages[1]
        var overlays = VerseOverlays()
        overlays.collectionVerses = [page.firstVerse, otherPage.firstVerse]
        let ayahBookmark = bookmark(.teal, at: page.firstVerse)
        let pageBookmark = PlacedReadingBookmark(
            id: "page", slot: .orange, place: .page(page), modifiedOn: .distantPast
        )
        overlays.readingBookmarks = [
            ayahBookmark, pageBookmark,
            bookmark(.red, at: otherPage.firstVerse),
            PlacedReadingBookmark(id: "other-page", slot: .teal, place: .page(otherPage), modifiedOn: .distantPast),
        ]

        let restricted = overlays.restricted(to: page)

        XCTAssertEqual(restricted.collectionVerses, [page.firstVerse])
        XCTAssertEqual(restricted.readingBookmarks, [ayahBookmark, pageBookmark])
        XCTAssertEqual(restricted.indicators(for: page.firstVerse), [.collection, .readingBookmark(.init(.teal))])
        XCTAssertTrue(restricted.indicators(for: otherPage.firstVerse).isEmpty)
        XCTAssertEqual(restricted.readingBookmarksByVerse, [page.firstVerse: [.init(.teal)]])
        XCTAssertEqual(restricted.pageReadingBookmarks(on: page), [.init(.orange)])
        XCTAssertTrue(restricted.pageReadingBookmarks(on: otherPage).isEmpty)
    }

    func test_annotationTypes_combinesBadgesWithoutTreatingHighlightsOrPageBookmarksAsBadges() {
        let page = Quran.hafsMadani1405.pages[0]
        let verse = page.firstVerse
        var overlays = VerseOverlays()
        overlays.notedVerses = [verse]
        overlays.collectionVerses = [verse]
        overlays.colorHighlights = [page.verses[1]: .green]
        overlays.readingBookmarks = [
            bookmark(.teal, at: verse), bookmark(.orange, at: verse),
            PlacedReadingBookmark(id: "page", slot: .red, place: .page(page), modifiedOn: .distantPast),
        ]

        XCTAssertEqual(overlays.indicators(for: verse), [.note, .collection, .readingBookmark(.init(.teal)), .readingBookmark(.init(.orange))])
        XCTAssertTrue(overlays.indicators(for: page.verses[1]).isEmpty)
        XCTAssertEqual(overlays.readingBookmarksByVerse, [verse: [.init(.teal), .init(.orange)]])
    }

    func test_renamingBookmark_preservesAnnotationWithoutScrolling() {
        let ayah = Quran.hafsMadani1405.suras[1].verses[4]
        var original = VerseOverlays()
        original.readingBookmarks = [bookmark(.teal, at: ayah)]
        var renamed = original
        renamed.readingBookmarks = [bookmark(.teal, at: ayah, name: "Hifz")]

        XCTAssertEqual(renamed.readingBookmarksByVerse, [ayah: [.init(.teal, name: "Hifz")]])
        XCTAssertEqual(renamed.indicators(for: ayah), [.readingBookmark(.init(.teal, name: "Hifz"))])
        XCTAssertEqual(renamed.indicators(for: ayah).map(\.id), original.indicators(for: ayah).map(\.id))
        XCTAssertNotEqual(renamed, original)
        XCTAssertFalse(renamed.needsScrolling(comparingTo: original))
        renamed.readingBookmarks = [bookmark(.teal, at: ayah)]
        XCTAssertEqual(renamed.readingBookmarksByVerse, original.readingBookmarksByVerse)
    }

    func test_bookmarkDateChanges_leaveWhatTheReaderShowsUnchanged() {
        let ayah = Quran.hafsMadani1405.suras[1].verses[4]
        let page = ayah.page
        var original = VerseOverlays()
        original.readingBookmarks = [
            bookmark(.teal, at: ayah),
            PlacedReadingBookmark(id: "page", slot: .red, place: .page(page), modifiedOn: .distantPast),
        ]
        var touched = VerseOverlays()
        touched.readingBookmarks = [
            PlacedReadingBookmark(id: "teal", slot: .teal, place: .ayah(ayah), modifiedOn: .distantFuture),
            PlacedReadingBookmark(id: "page", slot: .red, place: .page(page), modifiedOn: .distantFuture),
        ]

        XCTAssertEqual(touched.indicators(for: ayah), original.indicators(for: ayah))
        XCTAssertEqual(touched.readingBookmarksByVerse, original.readingBookmarksByVerse)
        XCTAssertEqual(touched.pageReadingBookmarks(on: page), original.pageReadingBookmarks(on: page))
    }

    func test_annotations_preserveAllPinsAndOtherTypesOnTheSameAyah() {
        let ayah = Quran.hafsMadani1405.suras[1].verses[4]
        var overlays = VerseOverlays()
        overlays.notedVerses = [ayah]
        overlays.collectionVerses = [ayah]
        overlays.readingBookmarks = ReadingBookmarkSlot.allCases.map { bookmark($0, at: ayah) }

        XCTAssertEqual(overlays.indicators(for: ayah), [
            .readingBookmark(.init(.teal)), .readingBookmark(.init(.orange)),
            .readingBookmark(.init(.red)), .collection, .note,
        ])
        XCTAssertEqual(overlays.readingBookmarksByVerse, [ayah: ReadingBookmarkSlot.allCases.map { .init($0) }])
    }

    func test_readingBookmarkSlots_followSlotOrderWhateverTheBookmarkOrder() {
        let page = Quran.hafsMadani1405.pages[1]
        var overlays = VerseOverlays()
        overlays.readingBookmarks = [
            bookmark(.orange, at: page.firstVerse),
            PlacedReadingBookmark(id: "page-orange", slot: .orange, place: .page(page), modifiedOn: .distantPast),
            bookmark(.red, at: page.firstVerse),
            PlacedReadingBookmark(id: "page-red", slot: .red, place: .page(page), modifiedOn: .distantPast),
            bookmark(.teal, at: page.firstVerse),
            PlacedReadingBookmark(id: "page-teal", slot: .teal, place: .page(page), modifiedOn: .distantPast),
        ]

        XCTAssertEqual(overlays.readingBookmarksByVerse, [page.firstVerse: [.init(.teal), .init(.red), .init(.orange)]])
        XCTAssertEqual(overlays.pageReadingBookmarks(on: page), [.init(.teal), .init(.red), .init(.orange)])
    }

    func test_indicators_showOneReadingBookmarkPerSlot() {
        let ayah = Quran.hafsMadani1405.suras[1].verses[4]
        var overlays = VerseOverlays()
        overlays.readingBookmarks = [
            bookmark(.teal, at: ayah, name: "Hifz"),
            PlacedReadingBookmark(id: "teal-copy", slot: .teal, place: .ayah(ayah), modifiedOn: .distantPast),
        ]

        XCTAssertEqual(overlays.indicators(for: ayah), [.readingBookmark(.init(.teal, name: "Hifz"))])
        XCTAssertEqual(overlays.readingBookmarksByVerse, [ayah: [.init(.teal, name: "Hifz")]])
    }

    func test_movingAndClearingPins_preservesOtherAnnotations() {
        let first = Quran.hafsMadani1405.suras[1].verses[4]
        let second = Quran.hafsMadani1405.suras[1].verses[5]
        var overlays = VerseOverlays()
        overlays.notedVerses = [first]
        overlays.readingBookmarks = [bookmark(.teal, at: first), bookmark(.orange, at: first)]

        overlays.readingBookmarks = [bookmark(.teal, at: second)]

        XCTAssertEqual(overlays.indicators(for: first), [.note])
        XCTAssertEqual(overlays.indicators(for: second), [.readingBookmark(.init(.teal))])
        XCTAssertEqual(overlays.readingBookmarksByVerse, [second: [.init(.teal)]])
    }

    func test_annotationChanges_doNotScrollTheReader() {
        let original = VerseOverlays()
        var updated = original
        updated.notedVerses = [Quran.hafsMadani1405.suras[1].verses[4]]

        XCTAssertFalse(updated.needsScrolling(comparingTo: original))
        XCTAssertNil(updated.verseToScrollTo(comparingTo: original))
    }

    func test_pageBookmarks_areExposedForThePageRibbonOnly() {
        let page = Quran.hafsMadani1405.pages[0]
        var overlays = VerseOverlays()
        overlays.readingBookmarks = [PlacedReadingBookmark(
            id: "teal", slot: .teal, place: .page(page),
            modifiedOn: .distantPast, name: "Hifz"
        )]

        XCTAssertTrue(overlays.readingBookmarksByVerse.isEmpty)
        XCTAssertTrue(overlays.indicators(for: page.firstVerse).isEmpty)
        XCTAssertEqual(overlays.pageReadingBookmarks(on: page), [.init(.teal, name: "Hifz")])
        XCTAssertTrue(overlays.pageReadingBookmarks(on: Quran.hafsMadani1405.pages[1]).isEmpty)
    }

    func test_readingBookmarkSlots_neverIncludeNotesOrCollections() {
        let ayah = Quran.hafsMadani1405.suras[1].verses[4]
        var overlays = VerseOverlays()
        overlays.notedVerses = [ayah]
        overlays.collectionVerses = [ayah]

        XCTAssertEqual(overlays.indicators(for: ayah), [.note, .collection])
        XCTAssertTrue(overlays.readingBookmarksByVerse.isEmpty)
    }

    private func bookmark(_ slot: ReadingBookmarkSlot, at ayah: AyahNumber, name: String? = nil) -> PlacedReadingBookmark {
        PlacedReadingBookmark(id: "\(slot)", slot: slot, place: .ayah(ayah), modifiedOn: .distantPast, name: name)
    }
}
