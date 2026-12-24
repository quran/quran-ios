//
//  PageSelectionRules.swift
//

/// Decides when a pager follows its selection and when the selection follows the pager.
///
/// The user wins: a selection that arrives while they move the pages is dropped, never replayed later.
/// Replaying used to pull the reader back to stale pages after a swipe. Once the pages settle, the pager writes the
/// visible page to a selection that no longer matches it.
struct PageSelectionRules<Page: Equatable> {
    // MARK: Lifecycle

    init(visiblePage: Page) {
        self.visiblePage = visiblePage
    }

    // MARK: Internal

    /// The page the pager last settled on.
    private(set) var visiblePage: Page

    /// The page a selection change is moving the pager to.
    private(set) var destination: Page?

    /// Whether the selection may differ from the visible page. Until the visible page is written to it, it's
    /// outdated, so it can't move the pager.
    private(set) var isSelectionStale = false

    /// Returns whether the pager should move to the newly selected page.
    mutating func select(_ page: Page, isUserPaging: Bool) -> Bool {
        guard page != destination ?? visiblePage else {
            return false
        }
        guard !isUserPaging, !isSelectionStale else {
            isSelectionStale = true
            return false
        }
        destination = page
        return true
    }

    /// The selection isn't one of the pages.
    mutating func rejectSelection() {
        isSelectionStale = true
    }

    /// The user stopped the move to the destination, so the pager settles wherever they leave it.
    mutating func userInterruptedMove() {
        if destination != nil {
            destination = nil
            isSelectionStale = true
        }
    }

    /// Records the page the pager settled on. Returns whether the visible page changed.
    mutating func settle(on page: Page) -> Bool {
        if page != destination ?? visiblePage {
            isSelectionStale = true
        }
        let changed = page != visiblePage
        visiblePage = page
        destination = nil
        return changed
    }

    /// The visible page was written to the selection.
    mutating func selectionUpdated() {
        isSelectionStale = false
    }
}
