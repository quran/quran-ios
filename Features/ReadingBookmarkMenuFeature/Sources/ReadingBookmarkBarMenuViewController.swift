#if QURAN_SYNC
//
//  ReadingBookmarkBarMenuViewController.swift
//

import NoorUI
import UIKit
import UIx

/// Holds the reader bar's reading bookmark popover. It starts the popover's tap guard once the presentation finishes,
/// widens the popover with Dynamic Type, and animates its height when the chevron turns it into the list.
@MainActor
public final class ReadingBookmarkBarMenuViewController: UIViewController {
    // MARK: Lifecycle

    init(viewModel: ReadingBookmarkBarMenuViewModel) {
        self.viewModel = viewModel
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: Public

    override public func viewDidLoad() {
        super.viewDidLoad()
        let view = ReadingBookmarkBarMenuView(viewModel: viewModel)
            .enableToastPresenter()
        addFullScreenChild(AutoUpdatingPreferredContentSizeHostingController(rootView: view))
    }

    override public func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        // Before the content lays out, so it reports its height at this width.
        preferredContentSize.width = preferredWidth
    }

    /// After the presentation transition, so taps during the popover's own animation don't count.
    override public func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        viewModel.didPresent()
    }

    override public func preferredContentSizeDidChange(forChildContentContainer container: UIContentContainer) {
        super.preferredContentSizeDidChange(forChildContentContainer: container)
        let size = CGSize(width: preferredWidth, height: container.preferredContentSize.height)
        guard size != preferredContentSize else {
            return
        }
        // Grows smoothly from the button to the list, but takes its first size at once.
        if preferredContentSize.height > 0, viewIfLoaded?.window != nil, !UIAccessibility.isReduceMotionEnabled {
            NoorAnimation.animate { self.preferredContentSize = size }
        } else {
            preferredContentSize = size
        }
    }

    /// Turns the popover into the list of every reading bookmark, as a long press on the ribbon does while it shows.
    /// Returns whether it did, which it doesn't while the list already shows.
    public func showList() -> Bool {
        viewModel.switchToList()
    }

    // MARK: Internal

    let viewModel: ReadingBookmarkBarMenuViewModel

    /// A popover's usual width, grown with Dynamic Type so a named reading doesn't wrap onto many lines, and kept a
    /// margin inside the window.
    static func preferredWidth(windowWidth: CGFloat?, traits: UITraitCollection) -> CGFloat {
        let scaled = UIFontMetrics(forTextStyle: .body).scaledValue(for: baseWidth, compatibleWith: traits)
        let width = min(max(baseWidth, scaled), maximumWidth)
        guard let windowWidth, windowWidth > 0 else {
            return width
        }
        return min(width, max(baseWidth, windowWidth - 2 * windowMargin))
    }

    // MARK: Private

    /// UIKit's default popover width.
    private static let baseWidth: CGFloat = 320
    /// Past this, lines get too long to read comfortably.
    private static let maximumWidth: CGFloat = 560
    /// The popover's room from the window's edges.
    private static let windowMargin: CGFloat = 16

    private var preferredWidth: CGFloat {
        let window = presentingViewController?.view.window ?? viewIfLoaded?.window
        return Self.preferredWidth(windowWidth: window?.bounds.width, traits: traitCollection)
    }
}
#endif
