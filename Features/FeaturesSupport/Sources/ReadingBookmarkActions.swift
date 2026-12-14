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

    /// The likely reading among `bookmarks`, every slot.
    public func likelySlot(among bookmarks: [ReadingBookmark]) -> ReadingBookmarkSlot {
        likely.slot(among: bookmarks.compactMap(PlacedReadingBookmark.init))
    }

    /// Removes `slot`'s reading bookmark when it's at `target`, and otherwise sets it or moves it there.
    ///
    /// Undo puts the bookmark back where it was, or clears a slot that was set, and restores the likely reading.
    ///
    /// - Parameters:
    ///   - bookmarks: Every slot as the caller last saw them, which decides between the three.
    ///   - naming: How the action named the reading, which the toast repeats.
    public func toggle(
        _ slot: ReadingBookmarkSlot,
        at target: ReadingBookmarkTarget,
        bookmarks: [ReadingBookmark],
        naming: ReadingBookmarkNaming
    ) async throws -> ReadingBookmarkChange {
        let previous = bookmarks.first { $0.slot == slot }.flatMap(PlacedReadingBookmark.init)
        let undo = undo(slot, restoring: previous, likelySlot: likely.chosenSlot)

        if let previous, target.currentPlacements.contains(previous.placement) {
            let cleared = try await service.clearReadingBookmark(in: slot)
            likely.choose(slot)
            let toast = ReadingBookmarkUndoToast.removed(previous, name: naming.toastName(of: previous), undo: undo)
            return ReadingBookmarkChange(bookmark: cleared, toast: toast)
        }

        let placed = try await service.addReadingBookmark(at: target.placement, slot: slot)
        likely.choose(slot)
        let name = naming.toastName(of: placed)
        let toast: Toast
        if previous != nil {
            let showsExplanation = !explanationPreferences.hasExplainedMove
            explanationPreferences.hasExplainedMove = true
            toast = ReadingBookmarkUndoToast.moved(to: placed, name: name, showsExplanation: showsExplanation, undo: undo)
        } else {
            let showsExplanation = !explanationPreferences.hasExplainedSave
            explanationPreferences.hasExplainedSave = true
            toast = ReadingBookmarkUndoToast.saved(placed, name: name, showsExplanation: showsExplanation, undo: undo)
        }
        return ReadingBookmarkChange(bookmark: ReadingBookmark(placed), toast: toast)
    }

    // MARK: Private

    private let service: MobileSyncReadingBookmarkService
    private let likely: LikelyReadingBookmark
    private let explanationPreferences = ReadingBookmarkExplanationPreferences.shared

    /// Puts `slot` back at `previous`, or clears it when it had none, and makes `likelySlot` the likely reading again.
    private func undo(
        _ slot: ReadingBookmarkSlot,
        restoring previous: PlacedReadingBookmark?,
        likelySlot: ReadingBookmarkSlot?
    ) -> () -> Void {
        { [service, likely] in
            likely.restoreChoice(likelySlot)
            Task {
                do {
                    if let previous {
                        try await service.addReadingBookmark(at: previous.placement, slot: slot)
                    } else {
                        try await service.clearReadingBookmark(in: slot)
                    }
                } catch {
                    crasher.recordError(error, reason: "Failed to undo reading bookmark change")
                }
            }
        }
    }
}
#endif
