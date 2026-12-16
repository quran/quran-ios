#if QURAN_SYNC
import MobileSyncTestSupport
import QuranAnnotations
import QuranKit
import XCTest
@testable import AnnotationsService

final class MobileSyncAyahHighlightServiceTests: XCTestCase {
    private let database = MobileSyncTestDatabase.shared
    private var service: MobileSyncAyahHighlightService!

    override func setUp() async throws {
        try await super.setUp()
        try await database.reset()
        service = MobileSyncAyahHighlightService(quranDataService: database.quranDataService)
    }

    override func tearDown() async throws {
        try await database.reset()
        service = nil
        try await super.tearDown()
    }

    func test_setHighlight_replacesExistingHighlights() async throws {
        try await service.setHighlight(.pink, for: [ayah(1), ayah(2)])
        try await service.setHighlight(.green, for: [ayah(1), ayah(2)])

        let highlights = try await storedHighlights(where: { $0.count == 2 })
        XCTAssertEqual(highlights[ayah(1)], .green)
        XCTAssertEqual(highlights[ayah(2)], .green)
    }

    func test_removeHighlight_removesExistingHighlights() async throws {
        try await service.setHighlight(.pink, for: [ayah(1), ayah(2)])

        try await service.removeHighlight(for: [ayah(1), ayah(2)])

        let highlights = try await storedHighlights(where: { $0.isEmpty })
        XCTAssertTrue(highlights.isEmpty)
    }

    func test_removeAllHighlights_removesOnlyThatColor() async throws {
        try await service.setHighlight(.pink, for: [ayah(1), ayah(2)])
        try await service.setHighlight(.green, for: [ayah(3)])

        try await service.removeAllHighlights(.pink)

        let highlights = try await storedHighlights(where: { $0.count == 1 })
        XCTAssertEqual(highlights, [ayah(3): .green])
    }

    func test_setHighlight_roundTripsEverySupportedColor() async throws {
        for color in HighlightColor.sortedColors {
            try await service.setHighlight(color, for: [ayah(1)])

            let highlights = try await storedHighlights(where: { $0[ayah(1)] == color })
            XCTAssertEqual(highlights[ayah(1)], color)
        }
    }

    func test_setHighlight_storesTheMatchingMobileSyncColor() async throws {
        try await service.setHighlight(.pink, for: [ayah(1)])
        try await service.setHighlight(.green, for: [ayah(2)])
        try await service.setHighlight(.blue, for: [ayah(3)])
        try await service.setHighlight(.yellow, for: [ayah(4)])
        try await service.setHighlight(.purple, for: [ayah(5)])

        let iterator = database.quranDataService.highlightsSequence().makeAsyncIterator()
        let highlights = try await iterator.next() ?? []

        // Other platforms read these colors, so a swapped mapping must fail even though it round-trips.
        let colors = highlights.map { "\($0.color) 1:\($0.ayah)" }
        XCTAssertEqual(colors.sorted(), ["blue 1:3", "green 1:2", "pink 1:1", "purple 1:5", "yellow 1:4"])
    }

    func test_highlightsSequence_mapsAyahsToTheGivenQuran() async throws {
        try await service.setHighlight(.green, for: [ayah(1)])

        let highlights = try await storedHighlights(quran: .hafsIndoPak, where: { !$0.isEmpty })

        let indoPakAyah = try XCTUnwrap(AyahNumber(quran: .hafsIndoPak, sura: 1, ayah: 1))
        XCTAssertEqual(highlights, [indoPakAyah: .green])
        XCTAssertEqual(highlights.keys.map(\.quran), [.hafsIndoPak])
    }

    func test_highlightedAyahsSequence_carriesEachHighlightsLastUpdatedDate() async throws {
        try await service.setHighlight(.pink, for: [ayah(1)])
        try await service.setHighlight(.green, for: [ayah(2)])
        let iterator = database.quranDataService.highlightsSequence().makeAsyncIterator()
        let stored = try await iterator.next() ?? []
        var highlightsIterator = service.highlightedAyahsSequence(quran: .hafsMadani1405).makeAsyncIterator()

        let highlights = try await highlightsIterator.next() ?? []

        let storedDates = Dictionary(uniqueKeysWithValues: stored.map { ($0.ayah, $0.lastUpdated) })
        XCTAssertEqual(Set(highlights), [
            HighlightedAyah(ayah: ayah(1), color: .pink, lastUpdated: try XCTUnwrap(storedDates[1])),
            HighlightedAyah(ayah: ayah(2), color: .green, lastUpdated: try XCTUnwrap(storedDates[2])),
        ])
    }

    private func storedHighlights(
        quran: Quran = .hafsMadani1405,
        where predicate: ([AyahNumber: HighlightColor]) -> Bool
    ) async throws -> [AyahNumber: HighlightColor] {
        var iterator = service.highlightsSequence(quran: quran).makeAsyncIterator()
        while let highlights = try await iterator.next() {
            if predicate(highlights) {
                return highlights
            }
        }
        throw HighlightTestError.expectedDatabaseStateNotObserved
    }

    private func ayah(_ number: Int) -> AyahNumber {
        AyahNumber(quran: .hafsMadani1405, sura: 1, ayah: number)!
    }
}

private enum HighlightTestError: Error {
    case expectedDatabaseStateNotObserved
}
#endif
