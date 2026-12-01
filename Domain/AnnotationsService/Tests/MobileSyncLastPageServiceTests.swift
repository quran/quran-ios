#if QURAN_SYNC
import MobileSync
import MobileSyncTestSupport
import QuranKit
import XCTest
@testable import AnnotationsService

@MainActor
final class MobileSyncLastPageServiceTests: XCTestCase {
    private let database = MobileSyncTestDatabase.shared
    private var service: MobileSyncLastPageService!

    override func setUp() async throws {
        try await super.setUp()
        try await database.reset()
        service = MobileSyncLastPageService(quranDataService: database.quranDataService)
    }

    override func tearDown() async throws {
        try await database.reset()
        service = nil
        try await super.tearDown()
    }

    func test_add_persistsReadingSessionAndPublishesLastPage() async throws {
        let quran = Quran.hafsMadani1405
        let page = quran.pages[10]
        let published = expectation(description: "Publishes the persisted last page")
        let observation = Task {
            do {
                for try await lastPages in service.lastPages(quran: quran)
                    where lastPages.first?.page == page
                {
                    published.fulfill()
                    return
                }
            } catch is CancellationError {
                return
            } catch {
                XCTFail("Unexpected observation error: \(error)")
            }
        }
        defer { observation.cancel() }

        let lastPage = try await service.add(page: page)

        XCTAssertEqual(lastPage.page, page)
        XCTAssertFalse(lastPage.id.isEmpty)
        await fulfillment(of: [published], timeout: 2)
    }

    func test_update_persistsNewPageOnExistingReadingSession() async throws {
        let quran = Quran.hafsMadani1405
        let original = try await service.add(page: quran.pages[10])

        let updated = try await service.update(lastPage: original, toPage: quran.pages[20])

        XCTAssertEqual(updated.id, original.id)
        XCTAssertEqual(updated.page, quran.pages[20])
        let sessions = database.quranDataService.readingSessionsSequence().makeAsyncIterator()
        let storedSessions = try await sessions.next()
        XCTAssertEqual(storedSessions?.count, 1)
        XCTAssertEqual(storedSessions?.first?.id, original.id)
        XCTAssertEqual(storedSessions?.first?.sura, quran.pages[20].firstVerse.sura.suraNumber)
        XCTAssertEqual(storedSessions?.first?.ayah, quran.pages[20].firstVerse.ayah)
    }

    func test_updateAdvancesModificationTime() async throws {
        let quran = Quran.hafsMadani1405
        let originalPage = quran.pages[10]
        let originalVerse = originalPage.firstVerse
        let originalSession = try await database.quranDataService.addReadingSession(
            sura: originalVerse.sura.suraNumber,
            ayah: originalVerse.ayah,
            timestamp: Date(timeIntervalSince1970: 1)
        )
        var iterator = service.lastPages(quran: quran).makeAsyncIterator()
        let originalValue = try await iterator.next()
        let original = try XCTUnwrap(originalValue?.first)

        let updated = try await service.update(lastPage: original, toPage: quran.pages[20])

        XCTAssertEqual(updated.id, originalSession.id)
        XCTAssertGreaterThan(updated.modifiedOn, original.modifiedOn)
    }

    func test_updateCollisionReturnsDestinationAndRemovesSource() async throws {
        let quran = Quran.hafsMadani1405
        let source = try await service.add(page: quran.pages[10])
        let destination = try await service.add(page: quran.pages[20])
        var iterator = service.lastPages(quran: quran).makeAsyncIterator()
        _ = try await iterator.next()

        let updated = try await service.update(lastPage: source, toPage: quran.pages[20])

        XCTAssertEqual(updated.id, destination.id)
        XCTAssertEqual(updated.page, quran.pages[20])
        XCTAssertGreaterThanOrEqual(updated.modifiedOn, destination.modifiedOn)
        let nextPublished = try await iterator.next()
        let published = try XCTUnwrap(nextPublished)
        XCTAssertEqual(published.map(\.id), [destination.id])
        XCTAssertEqual(published.map(\.page), [quran.pages[20]])

        let sessions = database.quranDataService.readingSessionsSequence().makeAsyncIterator()
        let nextStoredSessions = try await sessions.next()
        let storedSessions = try XCTUnwrap(nextStoredSessions)
        XCTAssertEqual(storedSessions.map(\.id), [destination.id])
    }

    func test_updateAfterSignOutRemovedSession_recordsVisitWithNewID() async throws {
        let quran = Quran.hafsMadani1405
        let original = try await service.add(page: quran.pages[10])
        try await database.reset()

        let updated = try await service.update(lastPage: original, toPage: quran.pages[20])

        XCTAssertNotEqual(updated.id, original.id)
        XCTAssertEqual(updated.page, quran.pages[20])
        let storedSessions = try await storedReadingSessions()
        XCTAssertEqual(storedSessions.map(\.id), [updated.id])
        XCTAssertEqual(storedSessions.first?.sura, quran.pages[20].firstVerse.sura.suraNumber)
        XCTAssertEqual(storedSessions.first?.ayah, quran.pages[20].firstVerse.ayah)
    }

    func test_updatePrunedSession_recordsVisitWithNewIDAndKeepsPrunedSessionRemoved() async throws {
        let quran = Quran.hafsMadani1405
        let originalVerse = quran.pages[10].firstVerse
        let originalSession = try await database.quranDataService.addReadingSession(
            sura: originalVerse.sura.suraNumber,
            ayah: originalVerse.ayah,
            timestamp: Date(timeIntervalSince1970: 1)
        )
        var iterator = service.lastPages(quran: quran).makeAsyncIterator()
        let originalValue = try await iterator.next()
        let original = try XCTUnwrap(originalValue?.first)
        for (index, page) in quran.pages[100 ..< 120].enumerated() {
            let verse = page.firstVerse
            _ = try await database.quranDataService.addReadingSession(
                sura: verse.sura.suraNumber,
                ayah: verse.ayah,
                timestamp: Date(timeIntervalSince1970: TimeInterval(index + 2))
            )
        }
        let sessionsAfterPrune = try await storedReadingSessions()
        XCTAssertFalse(sessionsAfterPrune.map(\.id).contains(originalSession.id))

        let updated = try await service.update(lastPage: original, toPage: quran.pages[20])

        XCTAssertNotEqual(updated.id, originalSession.id)
        XCTAssertEqual(updated.page, quran.pages[20])
        let storedSessions = try await storedReadingSessions()
        let storedUpdated = try XCTUnwrap(storedSessions.first { $0.id == updated.id })
        XCTAssertEqual(storedUpdated.sura, quran.pages[20].firstVerse.sura.suraNumber)
        XCTAssertEqual(storedUpdated.ayah, quran.pages[20].firstVerse.ayah)
        XCTAssertFalse(storedSessions.map(\.id).contains(originalSession.id))
    }

    func test_updateRemovedSessionOntoOccupiedVerse_returnsExistingSession() async throws {
        let quran = Quran.hafsMadani1405
        let original = try await service.add(page: quran.pages[10])
        try await database.reset()
        let destination = try await service.add(page: quran.pages[20])
        XCTAssertNotEqual(destination.id, original.id)

        let updated = try await service.update(lastPage: original, toPage: quran.pages[20])

        XCTAssertEqual(updated.id, destination.id)
        XCTAssertEqual(updated.page, quran.pages[20])
        let storedSessions = try await storedReadingSessions()
        XCTAssertEqual(storedSessions.map(\.id), [destination.id])
    }

    func test_lastPagesObserversCancelIndependently() async throws {
        let quran = Quran.hafsMadani1405
        let firstPage = quran.pages[10]
        let secondPage = quran.pages[20]
        let firstObserverPublished = expectation(description: "First observer publishes")
        let secondObserverPublishedFirstPage = expectation(description: "Second observer publishes first page")
        let secondObserverPublishedSecondPage = expectation(description: "Second observer remains active")
        let firstObservation = Task {
            var published = false
            do {
                for try await lastPages in service.lastPages(quran: quran) {
                    if !published, lastPages.contains(where: { $0.page == firstPage }) {
                        published = true
                        firstObserverPublished.fulfill()
                    }
                }
            } catch is CancellationError {
                return
            } catch {
                XCTFail("Unexpected first-observer error: \(error)")
            }
        }
        let secondObservation = Task {
            var publishedFirstPage = false
            do {
                for try await lastPages in service.lastPages(quran: quran) {
                    if !publishedFirstPage,
                       lastPages.contains(where: { $0.page == firstPage })
                    {
                        publishedFirstPage = true
                        secondObserverPublishedFirstPage.fulfill()
                    }
                    if lastPages.contains(where: { $0.page == secondPage }) {
                        secondObserverPublishedSecondPage.fulfill()
                        return
                    }
                }
            } catch is CancellationError {
                return
            } catch {
                XCTFail("Unexpected second-observer error: \(error)")
            }
        }
        defer {
            firstObservation.cancel()
            secondObservation.cancel()
        }

        _ = try await service.add(page: firstPage)
        await fulfillment(of: [firstObserverPublished, secondObserverPublishedFirstPage], timeout: 2)
        firstObservation.cancel()
        _ = try await service.add(page: secondPage)

        await fulfillment(of: [secondObserverPublishedSecondPage], timeout: 2)
    }

    func test_lastPagesKeepsNewestSessionPerPage() async throws {
        let quran = Quran.hafsMadani1405
        let firstVerse = try XCTUnwrap(AyahNumber(quran: quran, sura: 2, ayah: 283))
        let otherVerse = try XCTUnwrap(AyahNumber(quran: quran, sura: 2, ayah: 286))
        XCTAssertEqual(firstVerse.page.pageNumber, 49)
        XCTAssertEqual(otherVerse.page, firstVerse.page)
        let otherPage = quran.pages[10]
        _ = try await database.quranDataService.addReadingSession(
            sura: firstVerse.sura.suraNumber,
            ayah: firstVerse.ayah,
            timestamp: Date(timeIntervalSince1970: 1)
        )
        let newer = try await database.quranDataService.addReadingSession(
            sura: otherVerse.sura.suraNumber,
            ayah: otherVerse.ayah,
            timestamp: Date(timeIntervalSince1970: 3)
        )
        let other = try await database.quranDataService.addReadingSession(
            sura: otherPage.firstVerse.sura.suraNumber,
            ayah: otherPage.firstVerse.ayah,
            timestamp: Date(timeIntervalSince1970: 2)
        )
        var iterator = service.lastPages(quran: quran).makeAsyncIterator()

        let value = try await iterator.next()
        let lastPages = try XCTUnwrap(value)

        XCTAssertEqual(lastPages.map(\.page), [firstVerse.page, otherPage])
        XCTAssertEqual(lastPages.map(\.id), [newer.id, other.id])
        XCTAssertEqual(lastPages.map(\.modifiedOn), [newer.lastUpdated, other.lastUpdated])
    }

    func test_lastPagesDedupesPagesBeforeLimitingToTen() async throws {
        let quran = Quran.hafsMadani1405
        let pages = (1 ... 10).map { quran.pages[$0 * 10] }
        // pages[1] has two sessions, so without dedupe it fills two of the ten rows and pushes out pages[0].
        let duplicateVerse = try XCTUnwrap(pages[1].verses.dropFirst().first)
        let verses = [pages[0].firstVerse, pages[1].firstVerse, duplicateVerse] + pages.dropFirst(2).map(\.firstVerse)
        for (index, verse) in verses.enumerated() {
            _ = try await database.quranDataService.addReadingSession(
                sura: verse.sura.suraNumber,
                ayah: verse.ayah,
                timestamp: Date(timeIntervalSince1970: TimeInterval(index + 1))
            )
        }
        var iterator = service.lastPages(quran: quran).makeAsyncIterator()

        let value = try await iterator.next()
        let lastPages = try XCTUnwrap(value)

        XCTAssertEqual(lastPages.map(\.page), Array(pages.reversed()))
    }

    func test_lastPagesMapsCoordinatesInRequestedQuran() async throws {
        let sura = 2
        let ayah = 255
        let session = try await database.quranDataService.addReadingSession(
            sura: sura,
            ayah: ayah,
            timestamp: Date(timeIntervalSince1970: 1)
        )

        for quran in [Quran.hafsMadani1405, .hafsMadani1440, .hafsIndoPak] {
            var iterator = service.lastPages(quran: quran).makeAsyncIterator()

            let lastPages = try await iterator.next()
            let expectedAyah = try XCTUnwrap(
                AyahNumber(quran: quran, sura: sura, ayah: ayah)
            )

            XCTAssertEqual(lastPages?.map(\.id), [session.id])
            XCTAssertEqual(lastPages?.map(\.page), [expectedAyah.page])
        }
    }

    func test_lastPagesFiltersInvalidCoordinates() async throws {
        _ = try await database.quranDataService.addReadingSession(
            sura: 999,
            ayah: 999,
            timestamp: Date(timeIntervalSince1970: 1)
        )
        var iterator = service.lastPages(quran: .hafsMadani1405).makeAsyncIterator()

        let lastPages = try await iterator.next()

        XCTAssertEqual(lastPages, [])
    }

    func test_lastPagesSortsByModificationTimeThenIdentityAndLimitsToTen() async throws {
        let quran = Quran.hafsMadani1405
        let pages = (1 ... 11).map { quran.pages[$0 * 10] }
        let timestamps = [3.0, 12, 12, 1, 4, 5, 6, 7, 8, 9, 10].map(Date.init(timeIntervalSince1970:))
        var sessionIds: [String] = []
        for (page, timestamp) in zip(pages, timestamps) {
            let verse = page.firstVerse
            let session = try await database.quranDataService.addReadingSession(
                sura: verse.sura.suraNumber,
                ayah: verse.ayah,
                timestamp: timestamp
            )
            sessionIds.append(session.id)
        }
        var iterator = service.lastPages(quran: quran).makeAsyncIterator()

        let value = try await iterator.next()
        let lastPages = try XCTUnwrap(value)
        let tiedSessionIds = [sessionIds[1], sessionIds[2]].sorted()

        let newestFirst = [10, 9, 8, 7, 6, 5, 4, 0]

        XCTAssertEqual(lastPages.map(\.id), tiedSessionIds + newestFirst.map { sessionIds[$0] })
        XCTAssertEqual(lastPages.map(\.modifiedOn), [timestamps[1], timestamps[2]] + newestFirst.map { timestamps[$0] })
    }

    private func storedReadingSessions() async throws -> [MobileSyncReadingSession] {
        let iterator = database.quranDataService.readingSessionsSequence().makeAsyncIterator()
        return try await iterator.next() ?? []
    }
}
#endif
