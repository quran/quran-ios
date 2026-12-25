//
//  PagerFixture.swift
//

import SwiftUI
import UIx
import XCTest
@testable import NoorUI

/// Closes the fixture of each test.
@MainActor
class PagerTestCase: XCTestCase {
    // MARK: Internal

    var fixture: PagerFixture?

    override func tearDown() async throws {
        fixture?.close()
        fixture = nil
    }

    func makeFixture(
        selection: Int,
        pageCount: Int = 20,
        animated: Bool = false,
        pageDirection: LayoutDirection = .rightToLeft,
        deviceDirection: UITraitEnvironmentLayoutDirection = .leftToRight
    ) throws -> PagerFixture {
        let fixture = try PagerFixture(
            selection: selection,
            pageCount: pageCount,
            animated: animated,
            pageDirection: pageDirection,
            deviceDirection: deviceDirection
        )
        self.fixture = fixture
        return fixture
    }
}

/// A pager in a window, and the user's side of its scroll view.
///
/// XCTest can't touch a scroll view, so a swipe moves the content offset and calls the delegate like UIKit does.
@MainActor
final class PagerFixture {
    // MARK: Lifecycle

    init(
        selection: Int,
        pageCount: Int,
        animated: Bool,
        pageDirection: LayoutDirection,
        deviceDirection: UITraitEnvironmentLayoutDirection
    ) throws {
        model = PagerModel(selection: TestPage(id: selection), pages: (0 ..< pageCount).map { TestPage(id: $0) })
        let view = PagerTestView(model: model, animated: animated, pageDirection: pageDirection)
        let host = UIHostingController(rootView: view)
        let container = UIViewController()
        window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        window.rootViewController = container
        container.addFullScreenChild(host)
        container.setOverrideTraitCollection(UITraitCollection(layoutDirection: deviceDirection), forChild: host)
        window.makeKeyAndVisible()
        window.layoutIfNeeded()
        pager = try XCTUnwrap(host.findViewController(ofType: PagingViewController.self))
        // UIKit reads these flags from real touches, so replace its answers.
        object_setClass(pager.collectionView, SimulatedCollectionView.self)
        phase = .idle
        SimulatedCollectionView.animation = nil
        SimulatedCollectionView.startedAnimations = 0
        settle()
    }

    // MARK: Internal

    static let spacing: CGFloat = 12

    let model: PagerModel
    let window: UIWindow
    let pager: PagingViewController

    var phase: ScrollPhase {
        get { SimulatedCollectionView.phase }
        set { SimulatedCollectionView.phase = newValue }
    }

    var slotWidth: CGFloat {
        window.bounds.width + Self.spacing
    }

    var visiblePage: Int? {
        pager.pages.first { $0.value === pager.mostVisibleViewController }?.key as? Int
    }

    var loadedPages: [Int] {
        pager.pages.keys.compactMap { $0 as? Int }.sorted()
    }

    /// The pages whose views the pager exposes to accessibility; nil stands for anything else it exposes.
    var accessiblePages: [Int?] {
        (pager.view.accessibilityElements ?? []).map { element in
            pager.pages.first { $0.value.view === element as AnyObject }?.key as? Int
        }
    }

    /// The page's left edge in the window.
    func pageMinX(_ page: Int) throws -> CGFloat {
        let view = try XCTUnwrap(pager.pages[page]?.view)
        return view.convert(view.bounds, to: nil).minX
    }

    /// Rests a finger on the page.
    func touch() {
        phase = .touching
        pager.collectionView.touchObserver.touchesBegan([], with: UIEvent())
    }

    func liftTouch() {
        phase = .idle
        pager.collectionView.touchObserver.touchesEnded([], with: UIEvent())
    }

    func removePager() {
        model.isPagerShown = false
        window.rootViewController?.children.first?.view.setNeedsLayout()
        window.layoutIfNeeded()
    }

    func beginDrag() {
        phase = .dragging
        pager.scrollViewWillBeginDragging(pager.collectionView)
    }

    /// Moves the content offset; positive amounts reveal what's on the right.
    func scroll(byPages amount: CGFloat) {
        let collectionView = pager.collectionView
        let end = collectionView.contentSize.width - collectionView.bounds.width
        let x = min(max(collectionView.contentOffset.x + amount * slotWidth, 0), end)
        collectionView.setContentOffset(CGPoint(x: x, y: 0), animated: false)
        collectionView.layoutIfNeeded()
    }

    func show(page: Int) {
        let slot = CGFloat(model.pages.count - 1 - page)
        scroll(byPages: slot - pager.collectionView.contentOffset.x / slotWidth)
    }

    func endScrolling() {
        phase = .idle
        pager.scrollViewDidEndDecelerating(pager.collectionView)
    }

    func swipe(byPages amount: CGFloat) {
        beginDrag()
        scroll(byPages: amount / 2)
        phase = .decelerating
        pager.scrollViewDidEndDragging(pager.collectionView, willDecelerate: true)
        scroll(byPages: amount / 2)
        endScrolling()
        settle()
    }

    func resize(to size: CGSize) {
        window.frame = CGRect(origin: .zero, size: size)
        window.layoutIfNeeded()
        settle()
    }

    /// Lets SwiftUI update and the pager report.
    func settle() {
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        window.layoutIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))
    }

    /// Moves a running scroll animation, which doesn't progress in a window without a scene.
    func advanceAnimation(to progress: CGFloat = 1) {
        (pager.collectionView as? SimulatedCollectionView)?.advanceAnimation(to: progress)
    }

    func interruptAnimation() {
        (pager.collectionView as? SimulatedCollectionView)?.endAnimation()
    }

    func close() {
        phase = .idle
        SimulatedCollectionView.animation = nil
        window.isHidden = true
    }
}

enum ScrollPhase {
    case idle
    case touching
    case dragging
    case decelerating
}

/// Stands in for UIKit's touches and scroll animations, which don't run in tests.
///
/// Tests turn the pager's own collection view into this class, so it can't have stored properties.
final class SimulatedCollectionView: PagingCollectionView {
    static var phase = ScrollPhase.idle
    static var animation: (start: CGPoint, end: CGPoint)?
    static var startedAnimations = 0

    override var isTracking: Bool { Self.phase == .touching || Self.phase == .dragging }
    override var isDragging: Bool { Self.phase == .dragging || Self.phase == .decelerating }
    override var isDecelerating: Bool { Self.phase == .decelerating }

    override func setContentOffset(_ contentOffset: CGPoint, animated: Bool) {
        // Like UIKit, replacing a running animation ends it first and tells the delegate right away.
        if Self.animation != nil {
            endAnimation()
        }
        if animated {
            Self.animation = (self.contentOffset, contentOffset)
            Self.startedAnimations += 1
        } else {
            super.setContentOffset(contentOffset, animated: false)
        }
    }

    func advanceAnimation(to progress: CGFloat) {
        guard let animation = Self.animation else {
            return XCTFail("No animation is running")
        }
        let x = animation.start.x + (animation.end.x - animation.start.x) * progress
        super.setContentOffset(CGPoint(x: x, y: 0), animated: false)
        layoutIfNeeded()
        if progress == 1 {
            endAnimation()
        }
    }

    func endAnimation() {
        Self.animation = nil
        delegate?.scrollViewDidEndScrollingAnimation?(self)
    }
}

private struct PagerTestView: View {
    @ObservedObject var model: PagerModel
    let animated: Bool
    let pageDirection: LayoutDirection

    var body: some View {
        ZStack {
            if model.isPagerShown {
                PageViewController(
                    transitionStyle: .scroll,
                    navigationOrientation: .horizontal,
                    interPageSpacing: PagerFixture.spacing,
                    animated: animated,
                    selection: $model.selection,
                    onVisiblePageChanged: { model.visiblePageChanges += 1 }
                ) {
                    ForEach(model.pages) { page in
                        Text("Page \(page.id)")
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .preference(key: PagesPreferenceKey.self, value: [page.id])
                            .onAppear {
                                model.appearedPages.append(page.id)
                                model.appearedTitles.append(page.title)
                            }
                            .onDisappear { model.disappearedPages.append(page.id) }
                    }
                }
            }
        }
        .environment(\.layoutDirection, pageDirection)
        .onPreferenceChange(PagesPreferenceKey.self) { pages in
            MainActor.assumeIsolated { model.pagesSettingPreferences = pages }
        }
        .ignoresSafeArea()
    }
}

private struct PagesPreferenceKey: PreferenceKey {
    static let defaultValue: [Int] = []

    static func reduce(value: inout [Int], nextValue: () -> [Int]) {
        value += nextValue()
    }
}

@MainActor
final class PagerModel: ObservableObject {
    init(selection: TestPage, pages: [TestPage]) {
        self.selection = selection
        self.pages = pages
    }

    @Published var selection: TestPage
    @Published var pages: [TestPage]
    @Published var isPagerShown = true
    var visiblePageChanges = 0
    var appearedPages: [Int] = []
    var appearedTitles: [String] = []
    var disappearedPages: [Int] = []
    var pagesSettingPreferences: [Int] = []
}

struct TestPage: Identifiable, Equatable {
    let id: Int
    var title = ""
}
