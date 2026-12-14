#if QURAN_SYNC
import AnnotationsService
import Crashing
import NoorUI
import QuranAnnotations

/// A reading bookmark after a change, with the toast that tells the person and offers to undo it.
public struct ReadingBookmarkChange {
    public let bookmark: ReadingBookmark
    public let toast: Toast
}

/// Sets, moves, and removes reading bookmarks from the reader. The reading changed becomes the likely one.
@MainActor
public struct ReadingBookmarkActions {
    // MARK: Lifecycle

    public init(service: MobileSyncReadingBookmarkService, likely: LikelyReadingBookmark) {
        self.service = service
        self.likely = likely
    }

    // MARK: Public

    public let likely: LikelyReadingBookmark

    /// The likely reading among `bookmarks`, every slot.
    public func likelySlot(among bookmarks: [ReadingBookmark]) -> ReadingBookmarkSlot {
        likely.slot(among: bookmarks.compactMap(PlacedReadingBookmark.init))
    }

    /// Removes `slot`'s reading bookmark when it's at `target`, and otherwise sets it or moves it there.
    ///
    /// - Parameter bookmarks: Every slot as the caller last saw them, which decides between the three.
    public func toggle(
        _ slot: ReadingBookmarkSlot,
        at target: ReadingBookmarkTarget,
        bookmarks: [ReadingBookmark]
    ) async throws -> ReadingBookmarkChange {
        let previous = bookmarks.first { $0.slot == slot }.flatMap(PlacedReadingBookmark.init)
        let service = service

        if let previous, target.currentPlacements.contains(previous.placement) {
            let cleared = try await service.clearReadingBookmark(in: slot)
            likely.choose(slot)
            let toast = ReadingBookmarkUndoToast.removed(previous) {
                Self.restore(previous, service: service)
            }
            return ReadingBookmarkChange(bookmark: cleared, toast: toast)
        }

        let placed = try await service.addReadingBookmark(at: target.placement, slot: slot)
        likely.choose(slot)
        let toast: Toast
        if let previous {
            let showsExplanation = !explanationPreferences.hasExplainedMove
            explanationPreferences.hasExplainedMove = true
            toast = ReadingBookmarkUndoToast.moved(to: placed, showsExplanation: showsExplanation) {
                Self.restore(previous, service: service)
            }
        } else {
            let showsExplanation = !explanationPreferences.hasExplainedSave
            explanationPreferences.hasExplainedSave = true
            toast = ReadingBookmarkUndoToast.saved(placed, showsExplanation: showsExplanation)
        }
        return ReadingBookmarkChange(bookmark: ReadingBookmark(placed), toast: toast)
    }

    // MARK: Private

    private let service: MobileSyncReadingBookmarkService
    private let explanationPreferences = ReadingBookmarkExplanationPreferences.shared

    private static func restore(_ bookmark: PlacedReadingBookmark, service: MobileSyncReadingBookmarkService) {
        Task {
            do {
                try await service.addReadingBookmark(at: bookmark.placement, slot: bookmark.slot)
            } catch {
                crasher.recordError(error, reason: "Failed to restore reading bookmark")
            }
        }
    }
}
#endif
