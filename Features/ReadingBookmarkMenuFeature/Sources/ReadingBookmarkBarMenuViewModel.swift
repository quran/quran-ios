#if QURAN_SYNC
import FeaturesSupport
import Foundation
import NoorUI
import QuranAnnotations

/// The popover covers the ribbon, so the second tap of a quick double tap on the ribbon lands on it. It ignores taps for
/// about a double tap's length after it starts presenting.
enum ReadingBookmarkBarMenuTapGuard {
    static let delay: TimeInterval = 0.35

    static func acceptsTap(at date: Date, presentedAt: Date?) -> Bool {
        guard let presentedAt else {
            return false
        }
        return date.timeIntervalSince(presentedAt) >= delay
    }
}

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
        listShown: @escaping @MainActor () -> Void,
        now: @escaping () -> Date = Date.init
    ) {
        self.list = list
        self.mode = mode
        toggleLikelyAction = toggleLikely
        self.listShown = listShown
        self.now = now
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

    func willPresent() {
        if presentedAt == nil {
            presentedAt = now()
        }
    }

    /// Returns whether it took the change, so the popover closes.
    func toggleLikely() -> Bool {
        guard acceptsTap, let likely = list.likelyBookmark else {
            return false
        }
        return toggleLikelyAction(likely, list.target)
    }

    func showList() {
        guard acceptsTap, mode != .list else {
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
    private let now: () -> Date
    private var presentedAt: Date?

    private var acceptsTap: Bool {
        ReadingBookmarkBarMenuTapGuard.acceptsTap(at: now(), presentedAt: presentedAt)
    }
}
#endif
