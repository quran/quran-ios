#if QURAN_SYNC
import QuranAnnotations
import QuranKit
import UIKit
import XCTest
@testable import AnnotationsService
@testable import BookmarksFeature

/// The Bookmarks tab's highlight colors.
@MainActor
final class BookmarkCollectionsHighlightsTests: BookmarkCollectionsTestCase {
    func test_showHighlights_pushesAyahSetViewController() throws {
        let navigationController = UINavigationController()
        let sut = makeSUT(navigationController: navigationController)

        sut.showHighlights(.purple)

        XCTAssertTrue(navigationController.topViewController is AyahSetViewController)
        XCTAssertEqual(navigationController.topViewController?.title, HighlightColor.purple.localizedName)
    }

    func test_showHighlights_pushesOnlyThatColorsAyahsWithTheirStoredDates() async throws {
        let highlightService = makeHighlightService()
        let pinkAyahs = try [1, 2].map { try ayah($0) }
        try await highlightService.setHighlight(.pink, for: pinkAyahs)
        try await highlightService.setHighlight(.green, for: [try ayah(3)])
        var storedIterator = highlightService.highlightedAyahsSequence(quran: .hafsMadani1405).makeAsyncIterator()
        let stored = try await storedIterator.next()
        let storedPink = try XCTUnwrap(stored).filter { $0.color == .pink }
        let navigationController = UINavigationController()
        let sut = makeSUT(navigationController: navigationController)
        let task = Task { await sut.start() }
        defer { task.cancel() }
        await waitUntil { sut.highlights.count == 3 }

        sut.showHighlights(.pink)

        let pushed = try XCTUnwrap(navigationController.topViewController as? AyahSetViewController)
        let entries = pushed.rootView.viewModel.entries
        XCTAssertEqual(Set(entries.map(\.ayah)), Set(pinkAyahs))
        XCTAssertEqual(
            Dictionary(uniqueKeysWithValues: entries.map { ($0.ayah, $0.date) }),
            Dictionary(uniqueKeysWithValues: storedPink.map { ($0.ayah, Optional($0.lastUpdated)) })
        )
    }

    func test_removeAllHighlights_removesOnlySelectedColor() async throws {
        let highlightService = makeHighlightService()
        let pinkAyahs = try [1, 2].map { try XCTUnwrap(AyahNumber(quran: .hafsMadani1405, sura: 1, ayah: $0)) }
        let greenAyah = try XCTUnwrap(AyahNumber(quran: .hafsMadani1405, sura: 1, ayah: 3))
        try await highlightService.setHighlight(.pink, for: pinkAyahs)
        try await highlightService.setHighlight(.green, for: [greenAyah])
        let sut = makeSUT()
        let task = Task { await sut.start() }
        defer { task.cancel() }
        await waitUntil { sut.highlights.count == 3 }

        await sut.removeAllHighlights(.pink)

        await waitUntil { sut.highlights == [greenAyah: .green] }
        var iterator = highlightService.highlightsSequence(quran: .hafsMadani1405).makeAsyncIterator()
        let stored = try await iterator.next()
        XCTAssertEqual(stored, [greenAyah: .green])
        XCTAssertNil(sut.error)
    }

    // MARK: Private

    private func ayah(_ number: Int) throws -> AyahNumber {
        try XCTUnwrap(AyahNumber(quran: .hafsMadani1405, sura: 1, ayah: number))
    }
}
#endif
