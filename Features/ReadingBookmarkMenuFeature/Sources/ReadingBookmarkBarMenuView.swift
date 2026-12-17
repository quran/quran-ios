#if QURAN_SYNC
import NoorUI
import QuranAnnotations
import QuranKit
import SwiftUI
import UIx

/// The reader bar's reading bookmark popover: the likely reading's button, whose chevron turns it into the list of
/// every reading bookmark.
@MainActor
struct ReadingBookmarkBarMenuView: View {
    // MARK: Lifecycle

    init(viewModel: ReadingBookmarkBarMenuViewModel) {
        _viewModel = StateObject(wrappedValue: viewModel)
    }

    // MARK: Internal

    @StateObject var viewModel: ReadingBookmarkBarMenuViewModel

    var body: some View {
        // One layout replaces the other without a crossfade, so the button never shows over the list's title. The
        // popover animates its height instead.
        switch viewModel.mode {
        case .button:
            ReadingBookmarkBarButton(viewModel: viewModel, list: viewModel.list)
                .transition(.identity)
        case .list:
            ReadingBookmarkMenuView(viewModel: viewModel.list)
                .transition(.identity)
        }
    }
}

@MainActor
private struct ReadingBookmarkBarButton: View {
    // MARK: Internal

    let viewModel: ReadingBookmarkBarMenuViewModel
    @ObservedObject var list: ReadingBookmarkMenuViewModel

    var body: some View {
        ReadingBookmarkBarButtonContent(
            state: viewModel.buttonState,
            toggle: {
                if viewModel.toggleLikely() {
                    dismiss()
                }
            },
            showAll: {
                viewModel.showList()
            }
        )
        .task {
            await list.start()
        }
        .errorAlert(error: $list.error)
    }

    // MARK: Private

    @Environment(\.dismiss) private var dismiss
}

/// Without a surface of its own, so its halves' pressed highlights follow the popover's corners.
private struct ReadingBookmarkBarButtonContent: View {
    // MARK: Internal

    let state: AyahMenuUI.ReadingBookmarkState
    let toggle: AsyncAction
    let showAll: AsyncAction

    var body: some View {
        PreferredContentSizeMatchesScrollView {
            ScrollView {
                AyahMenuReadingBookmarkButton(
                    state: state,
                    fill: .none,
                    // The scroll view keeps the button's corners from following the popover's on their own.
                    cornerRadius: PopoverCorner.radius - Self.inset,
                    toggle: toggle,
                    showAll: showAll
                )
                .padding(Self.inset)
            }
        }
    }

    // MARK: Private

    /// Fixed, not scaled: it only keeps the halves' highlights off the popover's edge, which doesn't grow with text.
    private static let inset = 4.0
}

#Preview("Move here") {
    ReadingBookmarkBarButtonContent(
        state: .available(.init(
            slot: .teal,
            title: "Move here",
            name: nil,
            location: .elsewhere(.page(Quran.hafsMadani1405.pages[542])),
            showsNewBadge: false
        )),
        toggle: {},
        showAll: {}
    )
    .frame(width: 320)
}

#Preview("Remove · Named") {
    ReadingBookmarkBarButtonContent(
        state: .available(.init(slot: .orange, title: "Remove", name: "Khatmah", location: .here, showsNewBadge: false)),
        toggle: {},
        showAll: {}
    )
    .frame(width: 320)
}

#Preview("Loading") {
    ReadingBookmarkBarButtonContent(state: .loading, toggle: {}, showAll: {})
        .frame(width: 320)
}
#endif
