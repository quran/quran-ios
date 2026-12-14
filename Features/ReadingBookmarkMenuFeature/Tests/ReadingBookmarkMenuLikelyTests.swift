#if QURAN_SYNC
import AnnotationsService
import FeaturesSupport
import MobileSyncTestSupport
import QuranAnnotations
import QuranKit
import XCTest
@testable import ReadingBookmarkMenuFeature

/// The list's choices make the reading the reader offers first.
@MainActor
final class ReadingBookmarkMenuLikelyTests: XCTestCase {
    // MARK: Internal

    override func setUp() async throws {
        try await super.setUp()
        try await database.reset()
        service = MobileSyncReadingBookmarkService(quranDataService: database.quranDataService)
    }

    override func tearDown() async throws {
        try await database.reset()
        service = nil
        try await super.tearDown()
    }

    func test_selectSlot_makesItTheLikelyReading() async throws {
        let teal = try await service.addReadingBookmark(at: .ayah(ayah(1)), slot: .teal)
        let likely = LikelyReadingBookmark()
        likely.quranOpened(from: .teal)
        let sut = ReadingBookmarkMenuViewModel(
            service: service,
            actions: ReadingBookmarkActions(service: service, likely: likely),
            target: .ayah(ayah(2))
        )
        let startTask = await startMenu(sut)
        defer { startTask.cancel() }

        _ = await sut.select(.red)

        XCTAssertEqual(likely.slot(among: [teal]), .red)
    }

    // MARK: Private

    private let database = MobileSyncTestDatabase.shared
    private var service: MobileSyncReadingBookmarkService!

    private func ayah(_ number: Int) -> AyahNumber {
        AyahNumber(quran: .hafsMadani1405, sura: 1, ayah: number)!
    }
}
#endif
