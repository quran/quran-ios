#if QURAN_SYNC
//
//  ReadingBookmarkBarMenuViewController.swift
//

import NoorUI
import UIKit
import UIx

/// The reader bar's reading bookmark popover. On iOS 26 it morphs back into the ribbon for about half a second as it
/// closes, and a tap on the ribbon then opens a new one at once.
@MainActor
public final class ReadingBookmarkBarMenuViewController: UIViewController, ReplaceableWhileClosing {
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

    /// For a long press on the ribbon while the popover shows. Returns false when the list already shows.
    public func showList() -> Bool {
        viewModel.switchToList()
    }

    // MARK: Internal

    let viewModel: ReadingBookmarkBarMenuViewModel

    /// Grows with Dynamic Type so a named reading doesn't wrap onto many lines.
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
    private static let windowMargin: CGFloat = 16

    private var preferredWidth: CGFloat {
        let window = presentingViewController?.view.window ?? viewIfLoaded?.window
        return Self.preferredWidth(windowWidth: window?.bounds.width, traits: traitCollection)
    }
}
#endif
