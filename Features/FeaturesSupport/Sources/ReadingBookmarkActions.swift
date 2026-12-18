#if QURAN_SYNC
import AnnotationsService
import Crashing
import NoorUI
import QuranAnnotations

public struct ReadingBookmarkChange {
    public let bookmark: ReadingBookmark
    public let toast: Toast
    public let action: ReadingBookmarkTargetAction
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

    /// Prefers a reading saved at `target`, when there is one.
    public func likelySlot(among bookmarks: [ReadingBookmark], at target: ReadingBookmarkTarget?) -> ReadingBookmarkSlot {
        likely.slot(among: bookmarks.compactMap(PlacedReadingBookmark.init), here: target?.currentPlacements ?? [])
    }

    /// Removes `slot`'s reading bookmark when it's at `target`, and otherwise sets it or moves it there, deciding from
    /// `bookmarks` as the caller last saw them. Undo also restores the likely reading.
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
            return ReadingBookmarkChange(bookmark: cleared, toast: toast, action: .remove)
        }

        let placed = try await service.addReadingBookmark(at: target.placement, slot: slot)
        likely.choose(slot)
        let name = naming.toastName(of: placed)
        let toast: Toast
        let action: ReadingBookmarkTargetAction
        if previous != nil {
            action = .moveHere
            let showsExplanation = !explanationPreferences.hasExplainedMove
            explanationPreferences.hasExplainedMove = true
            toast = ReadingBookmarkUndoToast.moved(to: placed, name: name, showsExplanation: showsExplanation, undo: undo)
        } else {
            action = .setHere
            let showsExplanation = !explanationPreferences.hasExplainedSave
            explanationPreferences.hasExplainedSave = true
            toast = ReadingBookmarkUndoToast.saved(placed, name: name, showsExplanation: showsExplanation, undo: undo)
        }
        return ReadingBookmarkChange(bookmark: ReadingBookmark(placed), toast: toast, action: action)
    }

    // MARK: Private

    private let service: MobileSyncReadingBookmarkService
    private let likely: LikelyReadingBookmark
    private let explanationPreferences = ReadingBookmarkExplanationPreferences.shared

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
