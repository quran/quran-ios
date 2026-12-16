#if QURAN_SYNC
//
//  QuranViewController+ReadingBookmarkPopover.swift
//

import QuranKit
import ReadingBookmarkMenuFeature
import UIKit
import UIx
import VLogging

/// The reader bar's reading bookmark popover, and the pages it acts on.
@MainActor
struct ReaderReadingBookmarkPopover {
    // MARK: Lifecycle

    init(_ viewController: ReadingBookmarkBarMenuViewController? = nil, pages: [Page] = []) {
        self.viewController = viewController
        self.pages = pages
    }

    // MARK: Internal

    private(set) weak var viewController: ReadingBookmarkBarMenuViewController?
    let pages: [Page]

    /// Whether it acts on pages other than `pages`, so it closes once they show, like when audio turns the page.
    func isStale(showing pages: [Page]) -> Bool {
        viewController != nil && self.pages != pages
    }
}

extension QuranViewController {
    var readingBookmarkPopover: ReadingBookmarkBarMenuViewController? {
        guard let popover = presentedReadingBookmarkPopover, !popover.isBeingDismissed else {
            return nil
        }
        return popover
    }

    /// Presents the popover below the ribbon, which stays uncovered and takes taps, so a second tap closes it.
    func presentReadingBookmarkPopover(
        _ popover: ReadingBookmarkBarMenuViewController,
        at pages: [Page],
        presented: @escaping () -> Void
    ) {
        lastReadingBookmarkPopover = ReaderReadingBookmarkPopover(popover, pages: pages)
        let ribbon: UIView?
        if rail.isActive {
            ribbon = rail.bookmarkView
            rail.presentPopover(popover, from: .bookmark, ownBarItem: readingBookmarkNavigationButton, completion: presented)
        } else if let view = readingBookmarkNavigationButton.customView, view.window != nil {
            ribbon = view
            // From the bar item itself, iOS 26 grows the popover out of the bar's glass, over the ribbon. Pointing
            // from the reader's view at the ribbon puts it below the bar on every version.
            presentPopover(
                popover,
                pointingTo: self.view,
                at: view.convert(view.bounds, to: self.view),
                permittedArrowDirections: .up,
                completion: presented
            )
        } else {
            // The ribbon isn't on screen while the item is in the bar's overflow menu.
            ribbon = nil
            presentPopover(popover, pointingTo: readingBookmarkNavigationButton, completion: presented)
        }
        if let ribbon, presentedViewController === popover {
            popover.popoverPresentationController?.passthroughViews = [ribbon]
        }
    }

    @discardableResult
    func dismissReadingBookmarkPopover() -> Bool {
        guard let popover = presentedReadingBookmarkPopover else {
            return false
        }
        if popover.isBeingDismissed {
            return true
        }
        // Waits for an opening popover to finish, since UIKit ignores a dismissal mid-transition.
        dismissPresentedViewController(completion: nil)
        return true
    }

    /// Closes the popover once other pages show, since it acts on the pages it opened on.
    func dismissReadingBookmarkPopover(ifNotShowing pages: [Page]) {
        guard lastReadingBookmarkPopover.isStale(showing: pages) else {
            return
        }
        logger.info("Quran: close the reading bookmark popover for pages that no longer show")
        dismissReadingBookmarkPopover()
    }

    // MARK: Private

    /// The popover while it's presented, or opening or closing.
    private var presentedReadingBookmarkPopover: ReadingBookmarkBarMenuViewController? {
        guard let popover = lastReadingBookmarkPopover.viewController, presentedViewController === popover else {
            return nil
        }
        return popover
    }
}
#endif
