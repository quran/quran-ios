#if QURAN_SYNC
//
//  QuranViewController+ReadingBookmarkPopover.swift
//

import QuranKit
import ReadingBookmarkMenuFeature
import UIKit
import UIx
import VLogging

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

    /// Presents the popover from the ribbon. Where the ribbon stays uncovered (before iOS 26, and beside the rail),
    /// it takes taps, so a second tap closes the popover.
    func presentReadingBookmarkPopover(
        _ popover: ReadingBookmarkBarMenuViewController,
        at pages: [Page],
        presented: @escaping () -> Void
    ) {
        // On iOS 26 the last popover morphs closed for about half a second, and presenting before it ends corrupts
        // UIKit's state, so a tap in that time opens this one once it has closed.
        if presentedViewController?.isBeingDismissed == true {
            let queued = whenPresentationTransitionEnds { [weak self] in
                self?.presentReadingBookmarkPopover(popover, at: pages, presented: presented)
            }
            if queued {
                return
            }
        }
        lastReadingBookmarkPopover = ReaderReadingBookmarkPopover(popover, pages: pages)
        let ribbon: UIView?
        if rail.isActive {
            ribbon = rail.bookmarkView
            rail.presentPopover(popover, from: .bookmark, ownBarItem: readingBookmarkNavigationButton, completion: presented)
        } else {
            // Nil while the item is in the bar's overflow menu.
            ribbon = readingBookmarkNavigationButton.customView.flatMap { $0.window == nil ? nil : $0 }
            presentPopover(popover, pointingTo: readingBookmarkNavigationButton, completion: presented)
        }
        if let ribbon, presentedViewController === popover {
            popover.popoverPresentationController?.passthroughViews = [ribbon]
        }
    }

    @discardableResult
    func dismissReadingBookmarkPopover() -> Bool {
        guard readingBookmarkPopover != nil else {
            return false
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
