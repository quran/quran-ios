//
//  PagingViewController.swift
//

import UIKit
import VLogging

/// Pages horizontally through view controllers in a collection view.
///
/// It replaces `UIPageViewController`, whose private scroll view crashes with internal assertions when swipes are
/// interrupted or overlap with programmatic page changes.
///
/// The visible page and its neighbors stay loaded, so a swipe never starts on a blank page. A collection view has
/// cells only for what's on screen, so neighbors wait in an offscreen view until their cells need them.
public final class PagingViewController: UIViewController {
    // MARK: Lifecycle

    init(interPageSpacing: CGFloat, selection: AnyHashable) {
        self.interPageSpacing = interPageSpacing
        layout = PagingLayout(interPageSpacing: interPageSpacing)
        collectionView = PagingCollectionView(pagingLayout: layout)
        rules = PageSelectionRules(visiblePage: selection)
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: Public

    /// The view controller of the page that covers most of the pager.
    public var mostVisibleViewController: UIViewController? {
        layout.mostVisibleItem.flatMap { pages[pageIDs[$0]] }
    }

    override public func loadView() {
        let pagingView = PagingView()
        pagingView.visiblePageView = { [weak self] in self?.mostVisibleViewController?.viewIfLoaded }
        view = pagingView
    }

    override public func viewDidLoad() {
        super.viewDidLoad()

        // Hides the waiting pages, which are laid out beside the pager.
        view.clipsToBounds = true
        waitingView.isUserInteractionEnabled = false
        waitingView.accessibilityElementsHidden = true
        view.addSubview(waitingView)

        collectionView.register(UICollectionViewCell.self, forCellWithReuseIdentifier: Self.cellID)
        collectionView.dataSource = self
        collectionView.delegate = self
        collectionView.touchObserver.onTouchesEnded = { [weak self] in self?.settleSoon() }
        collectionView.onAccessibilityScroll = { [weak self] in self?.accessibilityScrollPage($0) ?? false }
        view.addSubview(collectionView)

        let center = NotificationCenter.default
        center.addObserver(self, selector: #selector(sceneDidEnterBackground), name: UIScene.didEnterBackgroundNotification, object: nil)
    }

    override public func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        layOutPages()
    }

    override public func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        settleImmediately()
    }

    // MARK: Internal

    let collectionView: PagingCollectionView

    /// Called when the selection has to change to the page at this index, because the user moved the pages or because
    /// a selection change was dropped.
    var onSelectionOutdated: ((Int) -> Void)?

    /// Called after the first page shows and after each page change completes.
    var onVisiblePageChanged: (() -> Void)?

    /// The loaded pages, by ID.
    private(set) var pages: [AnyHashable: UIViewController] = [:]

    /// Shows `selection` unless the user is moving the pages.
    ///
    /// `makePage` creates the page at an index of `pageIDs`. It's called again for a loaded page only if the page is
    /// one of `changedPages`.
    func update(
        pageIDs: [AnyHashable],
        changedPages: Set<AnyHashable> = [],
        selection: AnyHashable,
        isRightToLeft: Bool,
        animated: Bool,
        makePage: @escaping (Int) -> UIViewController
    ) {
        guard !pageIDs.isEmpty else {
            logger.error("Pager: ignoring an update without pages")
            return
        }
        self.makePage = makePage
        if pageIDs != self.pageIDs || isRightToLeft != layout.isRightToLeft {
            rearrange(pageIDs: pageIDs, selection: selection, isRightToLeft: isRightToLeft)
        }
        for page in changedPages {
            reloadPage(page)
        }
        guard isShowingPages else {
            rules = PageSelectionRules(visiblePage: selection)
            view.setNeedsLayout()
            return
        }
        select(selection, animated: animated)
    }

    // MARK: Private

    private static let cellID = "page"

    private let interPageSpacing: CGFloat
    private let layout: PagingLayout
    private let waitingView = UIView()

    private var rules: PageSelectionRules<AnyHashable>
    private var pageIDs: [AnyHashable] = []
    private var indices: [AnyHashable: Int] = [:]
    private var makePage: ((Int) -> UIViewController)?
    /// False until the first layout with a size and pages.
    private var isShowingPages = false
    /// Whether the pager itself is moving the scroll view, which can call the delegate about the scroll it replaces.
    private var isAdjustingOffset = false

    /// The page the pager is moving to, or else the one that covers most of it.
    private var targetIndex: Int? {
        rules.destination.flatMap { indices[$0] } ?? layout.mostVisibleItem
    }

    private func isAligned(to index: Int) -> Bool {
        abs(collectionView.contentOffset.x - layout.contentOffset(for: index).x) < 0.5
    }

    // MARK: - Moving

    private var canAnimate: Bool {
        // Animations don't progress in the background, where the recitation can still turn pages.
        guard let window = view.window, window.windowScene?.activationState != .background else {
            return false
        }
        return !UIAccessibility.isReduceMotionEnabled
    }

    /// Whether the user is moving the pages, or stopped them between two pages. A finger resting on a page isn't
    /// paging, so the recitation can still turn the page under it.
    private var isUserPaging: Bool {
        collectionView.isUserScrolling || (rules.destination == nil && !isAlignedToAPage)
    }

    private var isAlignedToAPage: Bool {
        layout.mostVisibleItem.map(isAligned) ?? true
    }

    private func select(_ page: AnyHashable, animated: Bool) {
        guard let index = indices[page] else {
            logger.error("Pager: the selected page isn't one of the pages")
            rules.rejectSelection()
            // Otherwise, the pager reports when it settles.
            if rules.destination == nil, !isUserPaging {
                reportSettledPage(pageChanged: false)
            }
            return
        }
        let runningSlide = rules.destination.flatMap { indices[$0] }
        guard rules.select(page, isUserPaging: isUserPaging) else {
            return
        }
        // Not `NoorAnimation`: the scroll view's own animation keeps the pages it passes on screen, and a touch can
        // stop it.
        if animated, canAnimate {
            slide(to: index, replacing: runningSlide)
        } else {
            settle(on: index)
        }
    }

    /// `runningSlide` is the page a slide was already moving to.
    private func slide(to index: Int, replacing runningSlide: Int?) {
        guard let start = layout.mostVisibleItem else {
            return
        }
        // Quick changes to one next page after another keep sliding from the current offset, over the pages between.
        let extendsSlide = layout.borrowedItem == nil && runningSlide.map { abs(index - $0) <= 1 } == true
        let isFar = abs(index - start) > 1 && !extendsSlide
        if isFar || layout.borrowedItem != nil {
            position(on: start)
        }
        if isFar {
            unloadPages(outside: start - 1 ... start + 1)
            layout.borrowedItem = (item: index, neighbor: start)
            layout.invalidateLayout()
            // The pages past the borrowed one are the wrong ones, so don't let a swipe reach them.
            collectionView.isScrollEnabled = false
        }
        if isAligned(to: index) {
            settle(on: index)
        } else {
            scroll(to: index)
        }
    }

    /// Scrolls to the page at `index`; `scrollViewDidEndScrollingAnimation` settles on it.
    private func scroll(to index: Int) {
        isAdjustingOffset = true
        collectionView.setContentOffset(layout.contentOffset(for: index), animated: true)
        isAdjustingOffset = false
    }

    /// Shows the page at `index` in its own place, stopping any scroll.
    private func position(on index: Int) {
        isAdjustingOffset = true
        if layout.borrowedItem != nil {
            layout.borrowedItem = nil
            layout.invalidateLayout()
        }
        collectionView.isScrollEnabled = true
        collectionView.setContentOffset(layout.contentOffset(for: index), animated: false)
        collectionView.layoutIfNeeded()
        isAdjustingOffset = false
    }

    // MARK: - Settling

    private func settle(on index: Int, isFirstPage: Bool = false) {
        // Even when it's aligned: a slide away from this page may have just started.
        position(on: index)
        let pageChanged = rules.settle(on: pageIDs[index]) || isFirstPage
        loadPages(around: index)
        if pageChanged || rules.isSelectionStale {
            reportSettledPage(pageChanged: pageChanged)
        }
    }

    /// Reports later, because pages can settle while SwiftUI updates its views.
    private func reportSettledPage(pageChanged: Bool) {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            if rules.isSelectionStale {
                rules.selectionUpdated()
                if let index = indices[rules.visiblePage] {
                    onSelectionOutdated?(index)
                }
            }
            if pageChanged {
                onVisiblePageChanged?()
            }
        }
    }

    /// Settles once the scroll view has processed the event that ended a touch or a scroll. It may start to decelerate.
    private func settleSoon() {
        DispatchQueue.main.async { [weak self] in
            self?.settleIfIdle()
        }
    }

    private func settleIfIdle() {
        guard isShowingPages, !collectionView.isUserInteracting, let index = targetIndex else {
            return
        }
        if isAligned(to: index) {
            settle(on: index)
        } else if canAnimate {
            scroll(to: index)
        } else {
            settle(on: index)
        }
    }

    private func settleImmediately() {
        if isShowingPages, let index = targetIndex {
            settle(on: index)
        }
    }

    @objc
    private func sceneDidEnterBackground(_ notification: Notification) {
        // Scrolling stops in the background, which could leave the pager between two pages.
        if notification.object as? UIScene === view.window?.windowScene {
            settleImmediately()
        }
    }

    // MARK: - Layout

    private func layOutPages() {
        let frame = view.bounds.insetBy(dx: -interPageSpacing / 2, dy: 0)
        let needsFirstPage = !isShowingPages && !pageIDs.isEmpty
        guard !view.bounds.isEmpty, needsFirstPage || collectionView.frame != frame else {
            return
        }
        // Resizing moves the content offset, so find the page first.
        let index = (isShowingPages ? targetIndex : nil) ?? indices[rules.visiblePage] ?? 0
        isAdjustingOffset = true
        waitingView.frame = view.bounds.offsetBy(dx: -frame.width, dy: 0)
        collectionView.frame = frame
        layout.invalidateLayout()
        guard !pageIDs.isEmpty else {
            isAdjustingOffset = false
            return
        }
        isShowingPages = true
        settle(on: index, isFirstPage: needsFirstPage)
    }

    /// Shows changed pages, keeping the page on screen if it's still one of them.
    private func rearrange(pageIDs: [AnyHashable], selection: AnyHashable, isRightToLeft: Bool) {
        let oldIndex = targetIndex ?? 0
        let oldPage = self.pageIDs.isEmpty ? nil : self.pageIDs[oldIndex]
        self.pageIDs = pageIDs
        indices = Dictionary(zip(pageIDs, pageIDs.indices), uniquingKeysWith: { first, _ in first })
        layout.itemCount = pageIDs.count
        layout.isRightToLeft = isRightToLeft
        layout.borrowedItem = nil
        for page in pages.keys where indices[page] == nil {
            unloadPage(page)
        }
        isAdjustingOffset = true
        collectionView.reloadData()
        isAdjustingOffset = false
        if isShowingPages {
            settle(on: oldPage.flatMap { indices[$0] } ?? indices[selection] ?? min(oldIndex, pageIDs.count - 1))
        }
    }

    // MARK: - Pages

    private func loadPages(around index: Int) {
        let neighborhood = (index - 1 ... index + 1).clamped(to: 0 ... pageIDs.count - 1)
        unloadPages(outside: neighborhood)
        for index in neighborhood where pages[pageIDs[index]] == nil {
            showPage(at: index, in: waitingView)
        }
    }

    private func unloadPages(outside neighborhood: ClosedRange<Int>) {
        for page in pages.keys {
            if let index = indices[page], !neighborhood.contains(index) {
                unloadPage(page)
            }
        }
    }

    /// Moves the page at `index` to `container`, loading it first if needed.
    private func showPage(at index: Int, in container: UIView) {
        if let page = pages[pageIDs[index]] {
            move(page, to: container)
        } else if let page = makePage?(index) {
            pages[pageIDs[index]] = page
            addChild(page)
            page.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            move(page, to: container)
            page.didMove(toParent: self)
        }
    }

    /// Moving within the window keeps the page's appearance, so SwiftUI's `onAppear` runs once per loaded page.
    private func move(_ page: UIViewController, to container: UIView) {
        if page.view.superview !== container {
            page.view.frame = container.bounds
            container.addSubview(page.view)
        }
    }

    /// Keeps the cell's page loaded and laid out while no cell shows it.
    private func takePage(from cell: UICollectionViewCell) {
        // Not by index path, which is outdated after the pages change.
        for page in pages.values where page.view.superview === cell.contentView {
            move(page, to: waitingView)
        }
    }

    /// Replaces a loaded page where it is.
    private func reloadPage(_ id: AnyHashable) {
        if let index = indices[id], let container = pages[id]?.view.superview {
            unloadPage(id)
            showPage(at: index, in: container)
        }
    }

    private func unloadPage(_ id: AnyHashable) {
        guard let page = pages.removeValue(forKey: id) else {
            return
        }
        page.willMove(toParent: nil)
        page.view.removeFromSuperview()
        page.removeFromParent()
    }

    // MARK: - Accessibility

    /// Handles VoiceOver's three-finger swipes like `UIPageViewController`: left moves to the next page, even in
    /// right-to-left order.
    private func accessibilityScrollPage(_ direction: UIAccessibilityScrollDirection) -> Bool {
        let step: Int
        switch direction {
        case .left, .next: step = 1
        case .right, .previous: step = -1
        default: return false
        }
        guard isShowingPages, let index = targetIndex.map({ $0 + step }), pageIDs.indices.contains(index) else {
            return false
        }
        // The user moved the pages, so their page replaces the one a selection change was moving to.
        rules.userInterruptedMove()
        settle(on: index)
        UIAccessibility.post(notification: .pageScrolled, argument: nil)
        return true
    }
}

// MARK: - Collection view

extension PagingViewController: UICollectionViewDataSource, UICollectionViewDelegate {
    public func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        pageIDs.count
    }

    public func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: Self.cellID, for: indexPath)
        takePage(from: cell)
        showPage(at: indexPath.item, in: cell.contentView)
        return cell
    }

    public func collectionView(_ collectionView: UICollectionView, didEndDisplaying cell: UICollectionViewCell, forItemAt indexPath: IndexPath) {
        takePage(from: cell)
    }

    public func scrollViewDidScroll(_ scrollView: UIScrollView) {
        // Long swiping may never settle, so also unload pages on the way. Loading neighbors waits until the pages
        // settle or the next swipe begins, to not slow down this one.
        guard !isAdjustingOffset, layout.borrowedItem == nil, let index = layout.mostVisibleItem else {
            return
        }
        unloadPages(outside: index - 1 ... index + 1)
    }

    public func scrollViewWillBeginDragging(_ scrollView: UIScrollView) {
        if rules.destination != nil {
            // The finger was already resting on the page when the slide began. The scroll view would finish the slide
            // under the drag, then jump back to the finger.
            isAdjustingOffset = true
            scrollView.setContentOffset(scrollView.contentOffset, animated: false)
            isAdjustingOffset = false
            rules.userInterruptedMove()
        }
        // Chained swipes don't settle in between, so load the page this one may reveal.
        if let index = layout.mostVisibleItem {
            loadPages(around: index)
        }
    }

    public func scrollViewDidEndDragging(_ scrollView: UIScrollView, willDecelerate decelerate: Bool) {
        settleSoon()
    }

    public func scrollViewDidEndDecelerating(_ scrollView: UIScrollView) {
        settleSoon()
    }

    public func scrollViewDidEndScrollingAnimation(_ scrollView: UIScrollView) {
        guard !isAdjustingOffset, let index = targetIndex else {
            return
        }
        if collectionView.isUserScrolling || (!isAligned(to: index) && collectionView.isUserInteracting) {
            // A touch stopped the slide. The scroll view moves to the nearest page when the touch ends.
            rules.userInterruptedMove()
        } else {
            settle(on: index)
        }
    }
}

/// Exposes only the visible page to accessibility. A collection view would also offer the pages that aren't on screen.
private final class PagingView: UIView {
    var visiblePageView: (() -> UIView?)?

    override var accessibilityElements: [Any]? {
        get { visiblePageView?().map { [$0] } }
        set {}
    }
}
