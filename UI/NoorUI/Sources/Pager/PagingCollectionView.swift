//
//  PagingCollectionView.swift
//

import UIKit
import UIKit.UIGestureRecognizerSubclass

/// The collection view of `PagingViewController`, one page wide plus the spacing between pages.
class PagingCollectionView: UICollectionView {
    // MARK: Lifecycle

    init(pagingLayout: PagingLayout) {
        super.init(frame: .zero, collectionViewLayout: pagingLayout)
        backgroundColor = .clear
        isPagingEnabled = true
        // Prefetched cells would take pages away from the ones on screen.
        isPrefetchingEnabled = false
        showsHorizontalScrollIndicator = false
        showsVerticalScrollIndicator = false
        alwaysBounceHorizontal = true
        contentInsetAdjustmentBehavior = .never
        // Leave status-bar taps to the visible page's scroll view.
        scrollsToTop = false
        allowsSelection = false
        allowsFocus = false
        if #available(iOS 17.0, *) {
            // It would stop between pages. Pages' own scroll views still scroll with the keyboard.
            allowsKeyboardScrolling = false
        }
        // The layout orders pages itself, so keep UIKit from also flipping offsets in right-to-left environments.
        semanticContentAttribute = .forceLeftToRight
        addGestureRecognizer(touchObserver)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: Internal

    let touchObserver = TouchObserver()

    var onAccessibilityScroll: ((UIAccessibilityScrollDirection) -> Bool)?

    /// Whether the user is scrolling the pages, and not only touching one of them.
    var isUserScrolling: Bool {
        isDragging || isDecelerating
    }

    /// Whether a touch, even a still one, or a scroll the user started is in progress.
    var isUserInteracting: Bool {
        touchObserver.isTouching || isTracking || isUserScrolling
    }

    override func accessibilityScroll(_ direction: UIAccessibilityScrollDirection) -> Bool {
        onAccessibilityScroll?(direction) ?? false
    }
}

/// Lays out one item per page in a row, in either direction.
final class PagingLayout: UICollectionViewLayout {
    // MARK: Lifecycle

    init(interPageSpacing: CGFloat) {
        self.interPageSpacing = interPageSpacing
        super.init()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: Internal

    var itemCount = 0
    var isRightToLeft = true

    /// A far item shown right next to `neighbor`, in place of the item that belongs there, to slide to it directly.
    var borrowedItem: (item: Int, neighbor: Int)?

    override var collectionViewContentSize: CGSize {
        CGSize(width: slotWidth * CGFloat(itemCount), height: collectionView?.bounds.height ?? 0)
    }

    /// The item whose page covers most of the collection view.
    var mostVisibleItem: Int? {
        guard let collectionView, slotWidth > 0, itemCount > 0 else {
            return nil
        }
        let slot = Int((collectionView.contentOffset.x / slotWidth).rounded())
        return item(inSlot: min(max(slot, 0), itemCount - 1))
    }

    /// The content offset that shows only `item`.
    func contentOffset(for item: Int) -> CGPoint {
        CGPoint(x: CGFloat(slot(of: item)) * slotWidth, y: 0)
    }

    override func layoutAttributesForItem(at indexPath: IndexPath) -> UICollectionViewLayoutAttributes? {
        let attributes = UICollectionViewLayoutAttributes(forCellWith: indexPath)
        attributes.frame = CGRect(
            x: contentOffset(for: indexPath.item).x + interPageSpacing / 2,
            y: 0,
            width: max(slotWidth - interPageSpacing, 0),
            height: collectionViewContentSize.height
        )
        return attributes
    }

    override func layoutAttributesForElements(in rect: CGRect) -> [UICollectionViewLayoutAttributes]? {
        guard slotWidth > 0, itemCount > 0 else {
            return []
        }
        // Clamp before converting to integers, which traps for infinite and null rects.
        let start = max((rect.minX / slotWidth).rounded(.down), 0)
        let end = min((rect.maxX / slotWidth).rounded(.up), CGFloat(itemCount))
        guard start < end else {
            return []
        }
        return (Int(start) ..< Int(end)).compactMap {
            layoutAttributesForItem(at: IndexPath(item: item(inSlot: $0), section: 0))
        }
    }

    override func shouldInvalidateLayout(forBoundsChange newBounds: CGRect) -> Bool {
        newBounds.size != collectionView?.bounds.size
    }

    // MARK: Private

    private let interPageSpacing: CGFloat

    /// Each slot, from left to right, holds a page and half of the spacing on each of its sides.
    private var slotWidth: CGFloat {
        collectionView?.bounds.width ?? 0
    }

    private var borrowedSlot: Int? {
        borrowedItem.map { borrowed in
            let isAfter = borrowed.item > borrowed.neighbor
            return ownSlot(of: borrowed.neighbor + (isAfter ? 1 : -1))
        }
    }

    private func ownSlot(of item: Int) -> Int {
        isRightToLeft ? itemCount - 1 - item : item
    }

    private func slot(of item: Int) -> Int {
        if let borrowedItem, let borrowedSlot, borrowedItem.item == item {
            return borrowedSlot
        }
        return ownSlot(of: item)
    }

    private func item(inSlot slot: Int) -> Int {
        if let borrowedItem, borrowedSlot == slot {
            return borrowedItem.item
        }
        // Mirroring is its own inverse.
        return ownSlot(of: slot)
    }
}

/// Watches touches without ever recognizing a gesture.
///
/// A scroll view reports the end of a drag, but not the end of a touch that didn't become one.
final class TouchObserver: UIGestureRecognizer {
    // MARK: Lifecycle

    init() {
        super.init(target: nil, action: nil)
        cancelsTouchesInView = false
        delaysTouchesEnded = false
    }

    // MARK: Internal

    private(set) var isTouching = false
    var onTouchesEnded: (() -> Void)?

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        isTouching = true
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {
        endIfNoTouchesRemain(event)
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) {
        endIfNoTouchesRemain(event)
    }

    override func reset() {
        super.reset()
        end()
    }

    override func canPrevent(_ preventedGestureRecognizer: UIGestureRecognizer) -> Bool {
        false
    }

    override func canBePrevented(by preventingGestureRecognizer: UIGestureRecognizer) -> Bool {
        false
    }

    // MARK: Private

    private func endIfNoTouchesRemain(_ event: UIEvent) {
        let remaining = event.touches(for: self)?.contains { $0.phase != .ended && $0.phase != .cancelled }
        if remaining != true {
            state = .failed
            end()
        }
    }

    private func end() {
        if isTouching {
            isTouching = false
            onTouchesEnded?()
        }
    }
}
