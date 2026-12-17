#if QURAN_SYNC
import FeaturesSupport
import Foundation
import NoorUI
import QuranAnnotations

@MainActor
final class ReadingBookmarkBarMenuViewModel: ObservableObject {
    enum Mode: Equatable {
        case button
        case list

        // MARK: Lifecycle

        init(showsList: Bool) {
            self = showsList ? .list : .button
        }
    }

    // MARK: Lifecycle

    init(
        list: ReadingBookmarkMenuViewModel,
        mode: Mode,
        toggleLikely: @escaping @MainActor (ReadingBookmark, ReadingBookmarkTarget) -> Bool,
        listShown: @escaping @MainActor () -> Void
    ) {
        self.list = list
        self.mode = mode
        toggleLikelyAction = toggleLikely
        self.listShown = listShown
    }

    // MARK: Internal

    let list: ReadingBookmarkMenuViewModel
    @Published private(set) var mode: Mode

    var buttonState: AyahMenuUI.ReadingBookmarkState {
        guard let likely = list.likelyBookmark else {
            return .loading
        }
        return .available(.init(likely, target: list.target))
    }

    /// Returns whether it took the change, so the popover closes.
    func toggleLikely() -> Bool {
        guard let likely = list.likelyBookmark else {
            return false
        }
        return toggleLikelyAction(likely, list.target)
    }

    func showList() {
        guard mode != .list else {
            return
        }
        mode = .list
        listShown()
    }

    /// For a long press on the ribbon while the popover shows. Returns whether it did.
    func switchToList() -> Bool {
        guard mode != .list else {
            return false
        }
        mode = .list
        return true
    }

    // MARK: Private

    private let toggleLikelyAction: @MainActor (ReadingBookmark, ReadingBookmarkTarget) -> Bool
    private let listShown: @MainActor () -> Void
}
#endif
