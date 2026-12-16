#if QURAN_SYNC
import FeaturesSupport
import Foundation
import NoorUI

/// The reader bar's reading bookmark popover opens under the finger that tapped the ribbon, so a quick second tap
/// would land on its button. It ignores taps until it has shown for a moment.
enum ReadingBookmarkBarMenuTapGuard {
    static let delay: TimeInterval = 0.3

    /// Whether a tap at `date` counts, for a popover that appeared at `appearedAt`, or nil before it appears.
    static func acceptsTap(at date: Date, appearedAt: Date?) -> Bool {
        guard let appearedAt else {
            return false
        }
        return date.timeIntervalSince(appearedAt) >= delay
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
    }

    // MARK: Lifecycle

    /// - Parameters:
    ///   - toggleLikely: Sets, moves, or removes the likely reading where the list saves, as the ribbon did.
    ///   - listShown: Called when the chevron shows the list.
    ///   - now: The clock for ignoring taps right after the popover appears.
    init(
        list: ReadingBookmarkMenuViewModel,
        mode: Mode,
        toggleLikely: @escaping @MainActor () -> Void,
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

    func didAppear() {
        if appearedAt == nil {
            appearedAt = now()
        }
    }

    /// Sets, moves, or removes the likely reading. Returns whether it did, so the popover closes.
    func toggleLikely() -> Bool {
        guard acceptsTap, list.likelyBookmark != nil else {
            return false
        }
        toggleLikelyAction()
        return true
    }

    func showList() {
        guard acceptsTap, mode != .list else {
            return
        }
        mode = .list
        listShown()
    }

    // MARK: Private

    private let toggleLikelyAction: @MainActor () -> Void
    private let listShown: @MainActor () -> Void
    private let now: () -> Date
    private var appearedAt: Date?

    private var acceptsTap: Bool {
        ReadingBookmarkBarMenuTapGuard.acceptsTap(at: now(), appearedAt: appearedAt)
    }
}
#endif
