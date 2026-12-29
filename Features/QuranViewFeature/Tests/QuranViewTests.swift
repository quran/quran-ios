import UIKit
import XCTest
@testable import NoorUI
@testable import QuranViewFeature

@MainActor
final class QuranViewTests: XCTestCase {
    func test_hidingBarsRemovesAudioBarScrollEdgeInteraction() throws {
        guard #available(iOS 26.0, *) else {
            throw XCTSkip("UIScrollEdgeElementContainerInteraction requires iOS 26.")
        }
        let context = makeSut()
        let interaction = try audioBarInteraction(in: context.audioView)

        context.sut.setBarsHidden(true)

        XCTAssertFalse(context.audioView.interactions.contains { $0 === interaction })
    }

    func test_layoutWhileBarsAreHiddenDoesNotRecreateAudioBarScrollEdgeInteraction() throws {
        guard #available(iOS 26.0, *) else {
            throw XCTSkip("UIScrollEdgeElementContainerInteraction requires iOS 26.")
        }
        let context = makeSut()
        context.sut.setBarsHidden(true)

        context.sut.layoutSubviews()

        XCTAssertTrue(
            context.audioView.interactions.compactMap { $0 as? UIScrollEdgeElementContainerInteraction }.isEmpty
        )
    }

    func test_showingBarsReconnectsAudioBarScrollEdgeInteractionToVerticalContentScrollView() throws {
        guard #available(iOS 26.0, *) else {
            throw XCTSkip("UIScrollEdgeElementContainerInteraction requires iOS 26.")
        }
        let context = makeSut()
        context.sut.setBarsHidden(true)

        context.sut.setBarsHidden(false)

        let interaction = try audioBarInteraction(in: context.audioView)
        XCTAssertIdentical(interaction.scrollView, context.contentScrollView)
    }

    func test_hidingBarsRemovesNavigationBarScrollEdgeInteraction() throws {
        guard #available(iOS 26.0, *) else {
            throw XCTSkip("UIScrollEdgeElementContainerInteraction requires iOS 26.")
        }
        let context = makeSut()
        let interaction = try scrollEdgeInteraction(in: context.sut.navigationBar)

        context.sut.setBarsHidden(true)

        XCTAssertFalse(context.sut.navigationBar.interactions.contains { $0 === interaction })
    }

    func test_layoutWhileBarsAreHiddenDoesNotRecreateNavigationBarScrollEdgeInteraction() throws {
        guard #available(iOS 26.0, *) else {
            throw XCTSkip("UIScrollEdgeElementContainerInteraction requires iOS 26.")
        }
        let context = makeSut()
        context.sut.setBarsHidden(true)

        context.sut.layoutSubviews()

        XCTAssertTrue(
            context.sut.navigationBar.interactions.compactMap { $0 as? UIScrollEdgeElementContainerInteraction }.isEmpty
        )
    }

    func test_showingBarsReconnectsNavigationBarScrollEdgeInteractionToVerticalContentScrollView() throws {
        guard #available(iOS 26.0, *) else {
            throw XCTSkip("UIScrollEdgeElementContainerInteraction requires iOS 26.")
        }
        let context = makeSut()
        context.sut.setBarsHidden(true)

        context.sut.setBarsHidden(false)

        let interaction = try scrollEdgeInteraction(in: context.sut.navigationBar)
        XCTAssertIdentical(interaction.scrollView, context.contentScrollView)
    }

    func test_refreshingScrollEdgeInteractionsReconnectsBarsToNewVisiblePage() throws {
        guard #available(iOS 26.0, *) else {
            throw XCTSkip("UIScrollEdgeElementContainerInteraction requires iOS 26.")
        }
        let context = makeSut()
        let newContentScrollView = context.contentScrollViews[1]
        context.showPage(1)

        context.sut.refreshScrollEdgeInteractions()

        let navigationInteraction = try scrollEdgeInteraction(in: context.sut.navigationBar)
        let audioInteraction = try audioBarInteraction(in: context.audioView)
        XCTAssertIdentical(navigationInteraction.scrollView, newContentScrollView)
        XCTAssertIdentical(audioInteraction.scrollView, newContentScrollView)
    }

    func test_hidingBarsImmediatelyHidesBarsWithoutChangingTheirAlpha() {
        let context = makeSut()

        context.sut.setBarsHidden(true)

        XCTAssertTrue(context.audioView.isHidden)
        XCTAssertTrue(context.sut.navigationBar.isHidden)
        XCTAssertEqual(context.audioView.alpha, 1)
        XCTAssertEqual(context.sut.navigationBar.alpha, 1)
    }

    func test_showingBarsUnhidesBars() {
        let context = makeSut()
        context.sut.setBarsHidden(true)

        context.sut.setBarsHidden(false)

        XCTAssertFalse(context.audioView.isHidden)
        XCTAssertFalse(context.sut.navigationBar.isHidden)
    }

    func test_animatedHidingEndsWithHiddenBarsAtFullAlpha() {
        let context = makeSut()
        let animationCompleted = expectation(description: "Animation completed")

        context.sut.setBarsHidden(true, animated: true) {
            animationCompleted.fulfill()
        }
        wait(for: [animationCompleted], timeout: 1)

        XCTAssertTrue(context.audioView.isHidden)
        XCTAssertTrue(context.sut.navigationBar.isHidden)
        XCTAssertEqual(context.audioView.alpha, 1)
        XCTAssertEqual(context.sut.navigationBar.alpha, 1)
    }

    func test_animatedShowingEndsWithVisibleBarsAtFullAlpha() {
        let context = makeSut()
        context.sut.setBarsHidden(true)
        let animationCompleted = expectation(description: "Animation completed")

        context.sut.setBarsHidden(false, animated: true) {
            animationCompleted.fulfill()
        }
        wait(for: [animationCompleted], timeout: 1)

        XCTAssertFalse(context.audioView.isHidden)
        XCTAssertFalse(context.sut.navigationBar.isHidden)
        XCTAssertEqual(context.audioView.alpha, 1)
        XCTAssertEqual(context.sut.navigationBar.alpha, 1)
    }

    func test_showingOnlyAudioBarKeepsNavigationBarHiddenWithoutScrollEdgeInteraction() throws {
        guard #available(iOS 26.0, *) else {
            throw XCTSkip("UIScrollEdgeElementContainerInteraction requires iOS 26.")
        }
        let context = makeSut()
        context.sut.setBarsHidden(true)

        context.sut.setAudioBarHidden(false)

        XCTAssertFalse(context.audioView.isHidden)
        XCTAssertTrue(context.sut.navigationBar.isHidden)
        XCTAssertTrue(
            context.sut.navigationBar.interactions.compactMap { $0 as? UIScrollEdgeElementContainerInteraction }.isEmpty
        )
    }

    func test_addingAudioBarWhileBarsAreHiddenKeepsItHidden() {
        let sut = QuranView()
        sut.setBarsHidden(true)
        let audioView = UIView()

        sut.addAudioBannerView(audioView)

        XCTAssertTrue(audioView.isHidden)
        XCTAssertFalse(audioView.isUserInteractionEnabled)
    }

    func test_audioBarKeepsToastsAbove() {
        let sut = QuranView()
        let audioView = UIView()

        sut.addAudioBannerView(audioView)

        XCTAssertTrue(audioView.keepsToastsAbove)
    }

    func test_controlsInSystemBars_keepTheOwnBarsHiddenAndTheBannerTransparent() {
        let context = makeSut()
        context.sut.showsControlsInSystemBars = true

        context.sut.setBarsHidden(false, animated: true)

        XCTAssertTrue(context.sut.navigationBar.isHidden)
        XCTAssertFalse(context.audioView.isHidden)
        XCTAssertEqual(context.audioView.alpha, 0)
        XCTAssertFalse(context.audioView.isUserInteractionEnabled)
        XCTAssertTrue(context.audioView.accessibilityElementsHidden)
    }

    func test_controlsLeavingSystemBars_restoreTheLastRequestedBars() {
        let context = makeSut()
        context.sut.showsControlsInSystemBars = true
        context.sut.setBarsHidden(true)

        context.sut.showsControlsInSystemBars = false

        XCTAssertTrue(context.sut.navigationBar.isHidden)
        XCTAssertTrue(context.audioView.isHidden)
        XCTAssertFalse(context.audioView.accessibilityElementsHidden)
    }

    func test_spaceIsLeftAloneWhileTheRecitationCannotBeToggled() {
        let context = makeSut()
        let delegate = QuranViewDelegateSpy(canTogglePlayPause: false)
        context.sut.delegate = delegate

        XCTAssertNil(spaceCommand(of: context.sut))
    }

    // Regression: on Mac, space activated the focused verse instead of pausing.
    func test_spaceTogglesTheRecitationFromTheReaderContent() throws {
        let context = makeSut()
        let delegate = QuranViewDelegateSpy(canTogglePlayPause: true)
        context.sut.delegate = delegate

        let space = try XCTUnwrap(spaceCommand(of: context.sut))
        XCTAssertEqual(space.modifierFlags, [])
        XCTAssertTrue(space.wantsPriorityOverSystemBehavior)
        let action = try XCTUnwrap(space.action)
        let contentView = try XCTUnwrap(context.sut.contentView)
        // Reachability only; UIKit's key-command lookup isn't exercised.
        XCTAssertIdentical(contentView.target(forAction: action, withSender: space) as AnyObject?, context.sut)

        context.sut.perform(action, with: space)

        XCTAssertEqual(delegate.playPauseKeyPresses, 1)
    }

    func test_spaceIsLeftToTextBeingEditedInTheReader() {
        let context = makeSut()
        let delegate = QuranViewDelegateSpy(canTogglePlayPause: true)
        context.sut.delegate = delegate
        let textField = UITextField(frame: CGRect(x: 0, y: 0, width: 200, height: 44))
        context.sut.addSubview(textField)
        let window = UIWindow(frame: context.sut.frame)
        window.rootViewController = context.retainedHostViewController
        window.makeKeyAndVisible()
        defer { window.isHidden = true }

        XCTAssertTrue(textField.becomeFirstResponder())

        XCTAssertNil(spaceCommand(of: context.sut))
    }

    private struct TestContext {
        let retainedHostViewController: UIViewController
        let sut: QuranView
        let pagingViewController: PagingViewController
        /// The scroll view of each page.
        let contentScrollViews: [UIScrollView]
        let audioView: UIView

        /// The scroll view of the page shown first.
        var contentScrollView: UIScrollView { contentScrollViews[0] }

        @MainActor
        func showPage(_ page: Int) {
            pagingViewController.update(
                pageIDs: Array(contentScrollViews.indices),
                selection: page,
                isRightToLeft: true,
                animated: false
            ) { index in
                let page = UIViewController()
                page.view.addSubview(contentScrollViews[index])
                return page
            }
        }
    }

    private final class QuranViewDelegateSpy: QuranViewDelegate {
        init(canTogglePlayPause: Bool) {
            self.canTogglePlayPause = canTogglePlayPause
        }

        private(set) var playPauseKeyPresses = 0
        private let canTogglePlayPause: Bool

        func onQuranViewTapped(_ quranView: QuranView) {}

        func canTogglePlayPause(in quranView: QuranView) -> Bool {
            canTogglePlayPause
        }

        func onQuranViewPlayPauseKeyPressed(_ quranView: QuranView) {
            playPauseKeyPresses += 1
        }
    }

    private func makeSut() -> TestContext {
        let sut = QuranView()
        sut.frame = CGRect(x: 0, y: 0, width: 390, height: 844)

        let hostViewController = UIViewController()
        hostViewController.view = sut

        let contentViewController = UIViewController()
        hostViewController.addChild(contentViewController)
        sut.addContentView(contentViewController.view)
        contentViewController.didMove(toParent: hostViewController)

        let contentScrollViews = (0 ..< 2).map { _ in
            let scrollView = UIScrollView(frame: sut.bounds)
            scrollView.contentSize = CGSize(width: sut.bounds.width, height: sut.bounds.height * 2)
            return scrollView
        }
        let pagingViewController = PagingViewController(interPageSpacing: 0, selection: 0)
        contentViewController.addChild(pagingViewController)
        contentViewController.view.addSubview(pagingViewController.view)
        pagingViewController.view.frame = sut.bounds
        pagingViewController.didMove(toParent: contentViewController)

        let audioView = UIView()
        sut.addAudioBannerView(audioView)
        let context = TestContext(
            retainedHostViewController: hostViewController,
            sut: sut,
            pagingViewController: pagingViewController,
            contentScrollViews: contentScrollViews,
            audioView: audioView
        )
        context.showPage(0)
        pagingViewController.view.layoutIfNeeded()
        sut.layoutSubviews()
        return context
    }

    private func spaceCommand(of quranView: QuranView) -> UIKeyCommand? {
        quranView.keyCommands?.first { $0.input == " " }
    }

    @available(iOS 26.0, *)
    private func audioBarInteraction(in audioView: UIView) throws -> UIScrollEdgeElementContainerInteraction {
        try scrollEdgeInteraction(in: audioView)
    }

    @available(iOS 26.0, *)
    private func scrollEdgeInteraction(in view: UIView) throws -> UIScrollEdgeElementContainerInteraction {
        try XCTUnwrap(view.interactions.compactMap { $0 as? UIScrollEdgeElementContainerInteraction }.first)
    }
}
