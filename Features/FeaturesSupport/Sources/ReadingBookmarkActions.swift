import AnnotationsService
import Combine
import Crashing
import NoorUI
import QuranAnnotations
import QuranKit

public struct ReadingBookmarkChange {
    public let bookmark: ReadingBookmark
    public let toast: Toast
    public let action: ReadingBookmarkTargetAction
}

/// Adds, sets, moves, clears, and deletes reading bookmarks from the reader. The reading set, moved, or cleared, or
/// added at a place, becomes the likely one.
@MainActor
public struct ReadingBookmarkActions {
    // MARK: Lifecycle

    public init(service: MobileSyncReadingBookmarkService, likely: LikelyReadingBookmark) {
        self.service = service
        self.likely = likely
    }

    // MARK: Public

    /// Fires before the bookmark `suggested(in:at:)` returns may change with the same bookmarks.
    public var suggestionChanges: AnyPublisher<Void, Never> {
        likely.$lastUsed.dropFirst().map { _ in }.eraseToAnyPublisher()
    }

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
            toast = savedToast(placed, name: name, undo: undo)
        }
        return ReadingBookmarkChange(bookmark: ReadingBookmark(placed), toast: toast, action: action)
    }

    /// Adds a bookmark in `slot`, one of `ReadingBookmarks.slotsToAdd`. Undo deletes it, and puts back the last used one.
    ///
    /// - Returns: The bookmark, with the saved toast when it has a `place`.
    /// - Throws: `ReadingBookmarkInUseError` when `slot` has a name or a place, and `TextLengthLimitError` when `name`
    ///   is blank or too long.
    public func add(
        named name: String,
        in slot: ReadingBookmarkSlot,
        at place: ReadingBookmarkPlace?,
        quran: Quran
    ) async throws -> (bookmark: ReadingBookmark, toast: Toast?) {
        let undoPoint = likely.undoPoint
        let added = try await service.addReadingBookmark(in: slot, name: name, at: place, quran: quran)
        guard let placed = PlacedReadingBookmark(added) else {
            return (added, nil)
        }
        likely.saved(added)
        let toast = savedToast(placed, name: placed.name) { [service, likely] in
            Task {
                do {
                    let deleted = try await service.deleteReadingBookmark(in: slot, quran: quran)
                    likely.undone(deleted, to: undoPoint)
                } catch {
                    crasher.recordError(error, reason: "Failed to undo adding a reading bookmark")
                }
            }
        }
        return (added, toast)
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
        let undoPoint = likely.undoPoint
        let deleted = try await service.deleteReadingBookmark(in: bookmark.slot, quran: quran)
        likely.deleted(deleted)
        let toast = ReadingBookmarkUndoToast.deleted(bookmark) { [service, likely] in
            Task {
                do {
                    let restored = try await service.restoreDeletedReadingBookmark(bookmark, quran: quran)
                    likely.undone(restored, to: undoPoint)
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

    private func savedToast(_ bookmark: PlacedReadingBookmark, name: String?, undo: @escaping () -> Void) -> Toast {
        let showsExplanation = !explanationPreferences.hasExplainedSave
        explanationPreferences.hasExplainedSave = true
        return ReadingBookmarkUndoToast.saved(bookmark, name: name, showsExplanation: showsExplanation, undo: undo)
    }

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
