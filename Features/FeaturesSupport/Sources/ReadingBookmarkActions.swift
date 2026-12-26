import AnnotationsService
import Crashing
import NoorUI
import QuranAnnotations
import QuranKit

public struct ReadingBookmarkChange {
    public let bookmark: ReadingBookmark
    public let toast: Toast
    public let action: ReadingBookmarkTargetAction
}

/// Sets, moves, clears, and deletes reading bookmarks from the reader. The reading set, moved, or cleared becomes the
/// likely one.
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
        let undo = undo(slot, restoring: previous, to: likely.undoPoint)

        if let previous, target.currentPlaces.contains(previous.place) {
            let cleared = try await service.clearReadingBookmark(in: slot)
            likely.saved(cleared)
            let toast = ReadingBookmarkUndoToast.cleared(previous, name: naming.toastName(of: previous), undo: undo)
            return ReadingBookmarkChange(bookmark: cleared, toast: toast, action: .clear)
        }

        let placed = try await service.setReadingBookmark(at: target.place, slot: slot)
        likely.saved(ReadingBookmark(placed))
        let name = naming.toastName(of: placed)
        let toast: Toast
        let action: ReadingBookmarkTargetAction
        if let previous {
            action = .moveHere
            let showsExplanation = !explanationPreferences.hasExplainedMove
            explanationPreferences.hasExplainedMove = true
            toast = ReadingBookmarkUndoToast.moved(
                to: placed,
                from: previous.place,
                name: name,
                showsExplanation: showsExplanation,
                undo: undo
            )
        } else {
            action = .setHere
            let showsExplanation = !explanationPreferences.hasExplainedSave
            explanationPreferences.hasExplainedSave = true
            toast = ReadingBookmarkUndoToast.saved(placed, name: name, showsExplanation: showsExplanation, undo: undo)
        }
        return ReadingBookmarkChange(bookmark: ReadingBookmark(placed), toast: toast, action: action)
    }

    /// Empties the name and the place of `bookmark`. Undo brings back both as the caller last saw them, and puts back
    /// the last used bookmark.
    ///
    /// - Parameter undoFailed: Tells the user why Undo changed nothing, such as `ReadingBookmarkInUseError`. The toast
    ///   can outlive the screen that deleted the bookmark.
    public func delete(
        _ bookmark: ReadingBookmark,
        quran: Quran,
        undoFailed: @escaping @MainActor (Error) -> Void
    ) async throws -> (bookmark: ReadingBookmark, toast: Toast) {
        let lastUsed = likely.lastUsed
        // `likely` isn't told: it drops a deleted bookmark once it observes it, and would keep offering a saved one.
        let deleted = try await service.deleteReadingBookmark(in: bookmark.slot, quran: quran)
        let toast = ReadingBookmarkUndoToast.deleted(bookmark) { [service, likely] in
            Task {
                do {
                    let restored = try await service.restoreDeletedReadingBookmark(bookmark, quran: quran)
                    likely.undone(restored, lastUsed: lastUsed)
                } catch {
                    undoFailed(error)
                }
            }
        }
        return (deleted, toast)
    }

    // MARK: Private

    private let service: MobileSyncReadingBookmarkService
    private let likely: LikelyReadingBookmark
    private let explanationPreferences = ReadingBookmarkExplanationPreferences.shared

    private func undo(
        _ slot: ReadingBookmarkSlot,
        restoring previous: PlacedReadingBookmark?,
        to undoPoint: LikelyReadingBookmark.UndoPoint
    ) -> () -> Void {
        { [service, likely] in
            Task {
                do {
                    let restored = if let previous {
                        try await ReadingBookmark(service.setReadingBookmark(at: previous.place, slot: slot))
                    } else {
                        try await service.clearReadingBookmark(in: slot)
                    }
                    likely.undone(restored, to: undoPoint)
                } catch {
                    crasher.recordError(error, reason: "Failed to undo reading bookmark change")
                }
            }
        }
    }
}
