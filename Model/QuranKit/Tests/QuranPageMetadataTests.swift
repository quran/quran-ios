//
//  QuranPageMetadataTests.swift
//
//
//  Created by OpenAI on 2026-04-25.
//

import XCTest
@testable import QuranKit

final class QuranPageMetadataTests: XCTestCase {
    private struct SkippedFirstPageReadingInfoRawData: QuranReadingInfoRawData {
        // MARK: Internal

        var arabicBesmAllah: String { base.arabicBesmAllah }
        var numberOfPages: Int { base.numberOfPages + 1 }
        var pagesToSkip: Int { 1 }

        var startPageOfSura: [Int] {
            base.startPageOfSura.map { $0 + pagesToSkip }
        }

        var startSuraOfPage: [Int] {
            [base.startSuraOfPage[0]] + base.startSuraOfPage
        }

        var startAyahOfPage: [Int] {
            [base.startAyahOfPage[0]] + base.startAyahOfPage
        }

        var numberOfAyahsInSura: [Int] { base.numberOfAyahsInSura }
        var isMakkiSura: [Bool] { base.isMakkiSura }
        var quarters: [(sura: Int, ayah: Int)] { base.quarters }

        // MARK: Private

        private let base = Madani1405QuranReadingInfoRawData()
    }

    // MARK: Internal

    func testMadaniReadingsKeepDefaultPageMetadata() {
        for quran in [Quran.hafsMadani1405, Quran.hafsMadani1440] {
            XCTAssertEqual(quran.numberOfPages, 604)
            XCTAssertEqual(quran.pagesToSkip, 0)
            XCTAssertEqual(quran.pages.count, 604)
            XCTAssertEqual(quran.pages.first?.pageNumber, 1)
            XCTAssertEqual(quran.pages.last?.pageNumber, 604)

            XCTAssertNotNil(Page(quran: quran, pageNumber: 1))
            XCTAssertNotNil(Page(quran: quran, pageNumber: 604))
            XCTAssertNil(Page(quran: quran, pageNumber: 605))

            XCTAssertEqual(quran.suras.first?.page.pageNumber, 1)
            XCTAssertEqual(quran.suras.last?.page.pageNumber, 604)
            XCTAssertEqual(quran.firstVerse.page.pageNumber, 1)
            XCTAssertEqual(quran.lastVerse.page.pageNumber, 604)
            XCTAssertEqual(quran.juzs.first?.page.pageNumber, 1)
            XCTAssertEqual(quran.juzs.last?.page.pageNumber, 582)
            XCTAssertEqual(quran.juzs.map(\.page), quran.juzs.map(\.firstVerse.page))
        }
    }

    func testIndoPakReadingUsesSkippedPageMetadata() {
        let quran = Quran.hafsIndoPak

        XCTAssertEqual(quran.numberOfPages, 611)
        XCTAssertEqual(quran.pagesToSkip, 1)
        XCTAssertEqual(quran.pages.count, 610)
        XCTAssertEqual(quran.pages.first?.pageNumber, 2)
        XCTAssertEqual(quran.pages.last?.pageNumber, 611)
        XCTAssertEqual(quran.pages.prefix(4).map(\.pageNumber), [2, 3, 4, 5])

        XCTAssertNil(Page(quran: quran, pageNumber: 1))
        XCTAssertNotNil(Page(quran: quran, pageNumber: 2))
        XCTAssertNotNil(Page(quran: quran, pageNumber: 611))
        XCTAssertNil(Page(quran: quran, pageNumber: 612))

        XCTAssertEqual(quran.suras[0].page.pageNumber, 2)
        XCTAssertEqual(quran.suras[1].page.pageNumber, 3)
        XCTAssertEqual(quran.suras[113].page.pageNumber, 611)
        XCTAssertEqual(quran.pages.last?.firstVerse.sura.suraNumber, 113)
        XCTAssertEqual(quran.pages.last?.firstVerse.ayah, 1)
        XCTAssertEqual(quran.pages.last?.lastVerse.sura.suraNumber, 114)
        XCTAssertEqual(quran.pages.last?.lastVerse.ayah, 6)
        XCTAssertTrue(quran.pages[0].isRightSide)
        XCTAssertFalse(quran.pages[1].isRightSide)
    }

    func testIndoPakJuzPagesUseFirstVersePages() {
        let juzs = Quran.hafsIndoPak.juzs

        XCTAssertEqual(juzs.map(\.page), juzs.map(\.firstVerse.page))
        XCTAssertEqual(
            juzs.map(\.page.pageNumber),
            [
                2, 23, 43, 63, 83, 103, 122, 143, 163, 183,
                202, 223, 243, 262, 283, 303, 323, 343, 363, 382,
                403, 423, 443, 463, 483, 503, 523, 543, 563, 587,
            ]
        )
    }

    func testIndoPakPagesStartAtTheFirstVerseOnTheirPage() throws {
        let quran = Quran.hafsIndoPak
        let expectedFirstVerses: [(page: Int, sura: Int, ayah: Int)] = [
            (371, 26, 65), (372, 26, 91), (373, 26, 118),
            (403, 29, 45), (404, 29, 53), (405, 29, 64),
            (494, 43, 50), (495, 43, 64), (496, 43, 80),
        ]
        for expected in expectedFirstVerses {
            let page = try XCTUnwrap(Page(quran: quran, pageNumber: expected.page))
            XCTAssertEqual(page.firstVerse.sura.suraNumber, expected.sura, "page \(expected.page)")
            XCTAssertEqual(page.firstVerse.ayah, expected.ayah, "page \(expected.page)")
        }

        let expectedVersePages: [(sura: Int, ayah: Int, page: Int)] = [
            (26, 91, 372),
            (29, 52, 403),
            (29, 53, 404),
            (43, 63, 494),
            (43, 64, 495),
        ]
        for expected in expectedVersePages {
            let verse = try XCTUnwrap(AyahNumber(quran: quran, sura: expected.sura, ayah: expected.ayah))
            XCTAssertEqual(verse.page.pageNumber, expected.page, "\(expected.sura):\(expected.ayah)")
        }
    }

    func testIndoPakReadingConfiguration() {
        XCTAssertTrue(Reading.allReadings.contains(.indoPak))
        XCTAssertEqual(Reading.indoPak.quran, .hafsIndoPak)
        XCTAssertEqual(Reading.indoPak.linePageMetrics, .indoPakLinePages)
        XCTAssertEqual(Reading.indoPak.linePageMetrics?.widthParameter, 1342)
        XCTAssertEqual(Reading.indoPak.imageAssetWidth, 1342)
        XCTAssertTrue(Reading.indoPak.usesLinePageDividers)
        XCTAssertTrue(Reading.indoPak.usesLinePageSidelines)
    }

    func testOnlyReadingsWithoutEmbeddedDecorationsDrawAyahNumbersAndSuraHeaders() {
        let readingsWithoutEmbeddedDecorations: Set<Reading> = [.hafs_1421, .hafs_1439, .hafs_1441]
        for reading in Reading.allReadings {
            XCTAssertEqual(reading.drawsAyahNumbersAndSuraHeaders, readingsWithoutEmbeddedDecorations.contains(reading), "\(reading)")
        }
    }

    func testOnlyIndoPakEnablesOptionalLinePageOverlays() {
        for reading in Reading.allReadings where reading != .indoPak {
            XCTAssertFalse(reading.usesLinePageDividers, "\(reading)")
            XCTAssertFalse(reading.usesLinePageSidelines, "\(reading)")
        }

        XCTAssertTrue(Reading.indoPak.usesLinePageDividers)
        XCTAssertTrue(Reading.indoPak.usesLinePageSidelines)
    }

    func testPageMushafMatchesEveryReadingPageLayout() {
        XCTAssertEqual(QuranPageMushaf.madani1405.rawValue, 0)
        XCTAssertEqual(QuranPageMushaf.madani1440.rawValue, 1)
        XCTAssertEqual(QuranPageMushaf.indoPak.rawValue, 2)

        for reading in Reading.allReadings {
            let expectedMushaf: QuranPageMushaf = switch reading {
            case .hafs_1405, .tajweed:
                .madani1405
            case .hafs_1421, .hafs_1439, .hafs_1440, .hafs_1441:
                .madani1440
            case .indoPak:
                .indoPak
            }
            XCTAssertEqual(reading.quran.pageMushaf, expectedMushaf)
        }
    }

    func testSkippedPageReadingExcludesSkippedPagesFromVisiblePages() {
        let quran = Quran(
            raw: SkippedFirstPageReadingInfoRawData(),
            pageMushaf: .madani1405
        )

        XCTAssertEqual(quran.numberOfPages, 605)
        XCTAssertEqual(quran.pagesToSkip, 1)
        XCTAssertEqual(quran.pages.count, 604)
        XCTAssertEqual(quran.pages.first?.pageNumber, 2)
        XCTAssertEqual(quran.pages.last?.pageNumber, 605)
        XCTAssertEqual(quran.pages.prefix(4).map(\.pageNumber), [2, 3, 4, 5])

        XCTAssertNil(Page(quran: quran, pageNumber: 1))
        XCTAssertNotNil(Page(quran: quran, pageNumber: 2))
        XCTAssertNotNil(Page(quran: quran, pageNumber: 605))
        XCTAssertNil(Page(quran: quran, pageNumber: 606))
    }

    func testSkippedPageReadingKeepsQuranNavigationOnFirstVisiblePage() {
        let quran = Quran(
            raw: SkippedFirstPageReadingInfoRawData(),
            pageMushaf: .madani1405
        )

        XCTAssertEqual(quran.pages.first?.firstVerse.sura.suraNumber, 1)
        XCTAssertEqual(quran.pages.first?.firstVerse.ayah, 1)
        XCTAssertEqual(quran.firstVerse.page.pageNumber, 2)
        XCTAssertEqual(quran.suras.first?.page.pageNumber, 2)
        XCTAssertEqual(quran.juzs.first?.page.pageNumber, 2)
        XCTAssertEqual(quran.juzs.last?.page.pageNumber, 583)
        XCTAssertEqual(quran.juzs.map(\.page), quran.juzs.map(\.firstVerse.page))
    }

    func testPageSideUsesVisiblePagePosition() {
        let madaniQuran = Quran.hafsMadani1405
        XCTAssertTrue(madaniQuran.pages[0].isRightSide)
        XCTAssertFalse(madaniQuran.pages[1].isRightSide)

        let skippedQuran = Quran(
            raw: SkippedFirstPageReadingInfoRawData(),
            pageMushaf: .madani1405
        )
        XCTAssertEqual(skippedQuran.pages[0].pageNumber, 2)
        XCTAssertTrue(skippedQuran.pages[0].isRightSide)
        XCTAssertFalse(skippedQuran.pages[1].isRightSide)
    }
}
