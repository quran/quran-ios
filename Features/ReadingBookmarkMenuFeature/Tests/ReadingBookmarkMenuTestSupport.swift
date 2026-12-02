#if QURAN_SYNC
import AnnotationsService
import QuranAnnotations
import QuranKit
import XCTest
@testable import ReadingBookmarkMenuFeature

@MainActor
extension XCTestCase {
    /// Starts the menu and waits until its bookmarks load. Cancel the returned task to stop observing.
    func startMenu(_ sut: ReadingBookmarkMenuViewModel) async -> Task<Void, Never> {
        let observed = expectation(description: "Loads reading bookmarks")
        var didFulfill = false
        let observation = sut.objectWillChange.receive(on: RunLoop.main).sink {
            guard !didFulfill, !sut.items.isEmpty, !sut.isMutating else {
                return
            }
            didFulfill = true
            observed.fulfill()
        }
        let task = Task { await sut.start() }

        await fulfillment(of: [observed], timeout: 2)
        observation.cancel()
        return task
    }

    func storedReadingBookmark(
        in slot: ReadingBookmarkSlot,
        service: MobileSyncReadingBookmarkService
    ) async throws -> ReadingBookmark? {
        var iterator = service.readingBookmarksSequence(quran: .hafsMadani1405).makeAsyncIterator()
        return try await iterator.next()?.first { $0.slot == slot }
    }
}
#endif
