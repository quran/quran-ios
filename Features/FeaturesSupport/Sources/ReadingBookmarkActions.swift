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

    /// The bookmark a button at `target` acts on.
    public func suggested(in bookmarks: ReadingBookmarks, at target: ReadingBookmarkTarget) -> ReadingBookmark {
        switch target {
        case .pages(_, let pages):
            bookmarks.suggested(pages: pages.sorted(), lastUsed: likely.lastUsed)
        case .ayah(let ayah):
            bookmarks.suggested(ayah: ayah, lastUsed: likely.lastUsed)
        }
    }

    /// Clears `bookmark` when it's at `target`, and otherwise sets it or moves it there, deciding from `bookmark` as
    /// the caller last saw it. Undo also puts back the last used bookmark.
    public func toggle(
        _ bookmark: ReadingBookmark,
        at target: ReadingBookmarkTarget,
        naming: ReadingBookmarkNaming
    ) async throws -> ReadingBookmarkChange {
        let slot = bookmark.slot
        let previous = PlacedReadingBookmark(bookmark)
        let undo = undo(slot, restoring: previous, lastUsed: likely.lastUsed)

        if let previous, target.currentPlacements.contains(previous.placement) {
            let cleared = try await service.clearReadingBookmark(in: slot)
            likely.saved(cleared)
            let toast = ReadingBookmarkUndoToast.removed(previous, name: naming.toastName(of: previous), undo: undo)
            return ReadingBookmarkChange(bookmark: cleared, toast: toast, action: .remove)
        }

        let placed = try await service.setReadingBookmark(at: target.placement, slot: slot)
        likely.saved(ReadingBookmark(placed))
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
        lastUsed: ReadingBookmarkSlot?
    ) -> () -> Void {
        { [service, likely] in
            Task {
                do {
                    let restored = if let previous {
                        try await ReadingBookmark(service.setReadingBookmark(at: previous.placement, slot: slot))
                    } else {
                        try await service.clearReadingBookmark(in: slot)
                    }
                    likely.undone(restored, lastUsed: lastUsed)
                } catch {
                    crasher.recordError(error, reason: "Failed to undo reading bookmark change")
                }
            }
        }
    }
}
