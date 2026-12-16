#if QURAN_SYNC
import FeaturesSupport
import Foundation
import NoorUI
import QuranAnnotations

/// The reader bar's reading bookmark popover can catch a tap meant for the ribbon, like a quick second tap. It ignores
/// taps until it has finished presenting and shown for a moment.
enum ReadingBookmarkBarMenuTapGuard {
    static let delay: TimeInterval = 0.5

    /// Whether a tap at `date` counts, for a popover that finished presenting at `presentedAt`, or nil before then.
    static func acceptsTap(at date: Date, presentedAt: Date?) -> Bool {
        guard let presentedAt else {
            return false
        }
        return date.timeIntervalSince(presentedAt) >= delay
    }
}

/// The reader bar's reading bookmark popover: the likely reading's button, whose chevron turns the popover into the
/// list of every reading bookmark.
@MainActor
final class ReadingBookmarkBarMenuViewModel: ObservableObject {
    enum Mode: Equatable {
        /// The likely reading's button.
        case button
        /// Every reading bookmark, as their list shows them.
        case list

        // MARK: Lifecycle

        init(showsList: Bool) {
            self = showsList ? .list : .button
        }
    }

    // MARK: Lifecycle

    /// - Parameters:
    ///   - toggleLikely: Sets, moves, or removes the reading the button shows, as it shows it, at the list's target.
    ///     Returns whether it took the change, so the popover closes.
    ///   - listShown: Called when the chevron shows the list.
    ///   - now: The clock for ignoring taps right after the popover presents.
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

    /// The likely reading's button, like the ayah menu's for the pages on screen.
    var buttonState: AyahMenuUI.ReadingBookmarkState {
        guard let likely = list.likelyBookmark else {
            return .loading
        }
        return .available(.init(likely, target: list.target))
    }

    /// Called once the popover finishes presenting, which starts the moment it ignores taps.
    func didPresent() {
        if presentedAt == nil {
            presentedAt = now()
        }
    }

    /// Sets, moves, or removes the reading the button shows. Returns whether it did, so the popover closes.
    func toggleLikely() -> Bool {
        guard acceptsTap, let likely = list.likelyBookmark else {
            return false
        }
        return toggleLikelyAction(likely, list.target)
    }

    /// Turns the popover into the list from its chevron.
    func showList() {
        guard acceptsTap, mode != .list else {
            return
        }
        mode = .list
        listShown()
    }

    /// Turns the popover into the list without the chevron, as a long press on the ribbon does while it shows.
    /// Returns whether it did.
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
