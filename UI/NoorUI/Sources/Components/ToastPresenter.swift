//
//  ToastPresenter.swift
//
//
//  Created by Mohamed Afifi on 2024-09-22.
//

import UIKit
import UIx
import VLogging

@MainActor
public class ToastPresenter {
    // MARK: Lifecycle

    private init() {}

    // MARK: Public

    public static let shared = ToastPresenter()

    /// Shows `toast` in `windowScene`, lifted above the bars at the bottom that keep toasts above them.
    public func showToast(_ toast: Toast, in windowScene: UIWindowScene) {
        showToast(toast, in: ToastTarget(windowScene: windowScene))
    }

    /// Dismisses the toast with `id` if it's showing, or drops it if it's waiting to show.
    public func dismissToast(withID id: UUID) {
        // Runs after the `showToast` calls before it have queued their toasts.
        DispatchQueue.main.async {
            self.queue.removeWaiting(id: id)
            guard self.queue.showing?.toast.id == id, let contentID = self.presentationState.contentID else { return }
            self.performDismissal(.content(contentID))
        }
    }

    // MARK: Internal

    /// Updates the status bar from the app's screens while a toast shows over them: UIKit asks only
    /// the topmost window, the toast's.
    func setNeedsStatusBarAppearanceUpdate() {
        currentContainerVC?.setNeedsStatusBarAppearanceUpdate()
    }

    /// Updates the home indicator from the app's screens while a toast shows over them.
    func setNeedsUpdateOfHomeIndicatorAutoHidden() {
        currentContainerVC?.setNeedsUpdateOfHomeIndicatorAutoHidden()
    }

    /// Moves the showing toast, once the bars at the bottom settle, to clear them as they move, show or hide.
    func setNeedsPlacementUpdate() {
        guard currentContainerVC != nil, !isPlacementUpdateScheduled else { return }
        // Coalesces the bursts of changes a layout pass or an animation makes.
        isPlacementUpdateScheduled = true
        DispatchQueue.main.async {
            self.isPlacementUpdateScheduled = false
            self.currentContainerVC?.updatePlacement()
        }
    }

    // MARK: Private

    /// The window scene a toast shows in, and the view it shows from, whose screen's bars it clears.
    private struct ToastTarget {
        let windowScene: UIWindowScene
        weak var view: UIView?
        /// How far `view`'s screen's bars reached above the window's bottom edge when the toast was requested,
        /// for when `view` has left its window.
        var screenBarsHeight: CGFloat = 0

        /// How far `view`'s screen's bars, like a tab bar, reach above the window's bottom edge.
        @MainActor var currentScreenBarsHeight: CGFloat {
            guard let view, view.window != nil else {
                return screenBarsHeight
            }
            return view.bottomBarsHeight
        }
    }

    private var queue = ToastQueue<ToastTarget>()
    private var currentToastWindow: ToastWindow?
    private var currentContainerVC: ToastContainerViewController?
    private var currentToastVC: ToastHostingController?
    private var timer: ToastTimer?
    private var isPlacementUpdateScheduled = false
    private let screenFollower = ToastScreenFollower()
    /// Keyed by presentation and content rather than `Toast.id`, so a stale timeout or action can't dismiss
    /// a toast shown again or the toast that replaced it.
    private var presentationState = ToastPresentationState()
    private var holdEndObservers: [NSObjectProtocol] = []

    private func showToast(_ toast: Toast, in target: ToastTarget) {
        DispatchQueue.main.async {
            if self.canReplaceShowingToast(in: target), self.queue.replaceShowing(with: toast, to: target) {
                self.replaceShowingToast(with: toast, in: target)
            } else {
                self.queue.append(toast, to: target)
                self.displayNextToast()
            }
        }
    }

    private func canReplaceShowingToast(in target: ToastTarget) -> Bool {
        presentationState.canReplace && queue.showing?.target.windowScene === target.windowScene
    }

    /// Expects the queue to show `toast` already. The replaced toast's `onUserDismiss` won't run, since a
    /// user dismissal reads the queue's showing toast.
    private func replaceShowingToast(with toast: Toast, in target: ToastTarget) {
        guard let contentID = presentationState.replaceContent() else { return }
        currentToastVC?.replaceToast(with: toast, dismiss: { [weak self] in self?.dismissToast(.content(contentID)) })
        currentContainerVC?.placement = placement(for: toast, from: target)
        currentContainerVC?.updatePlacement()
        timer?.restart(duration: toast.duration(isVoiceOverRunning: UIAccessibility.isVoiceOverRunning)) { [weak self] in
            self?.dismissToast(.content(contentID))
        }
        if timer?.isHeld(by: .voiceOverFocus) == true, let toastView = currentToastVC?.view {
            // VoiceOver doesn't read the focused toast's new text by itself; focusing the toast again reads it.
            toastView.layoutIfNeeded()
            UIAccessibility.post(notification: .layoutChanged, argument: toastView)
        } else {
            announce(toast, contentID: contentID)
        }
    }

    private func displayNextToast() {
        guard let next = queue.showNext() else { return }
        present(toast: next.toast, in: next.target)
    }

    private func present(toast: Toast, in target: ToastTarget) {
        let (toastID, contentID) = presentationState.present()
        timer?.cancel()
        timer = ToastTimer(duration: toast.duration(isVoiceOverRunning: UIAccessibility.isVoiceOverRunning)) { [weak self] in
            self?.dismissToast(.content(contentID))
        }

        let toastVC = ToastHostingController(
            toast: toast,
            dismiss: { [weak self] in self?.dismissToast(.content(contentID)) },
            userDismiss: { [weak self] in self?.dismissToast(.presentation(toastID), byUser: true) },
            voiceOverFocusChange: { [weak self] isFocused in
                guard self?.presentationState.presentationID == toastID else { return }
                self?.timer?.setHeld(isFocused, by: .voiceOverFocus)
            }
        )

        let containerVC = ToastContainerViewController(
            toastViewController: toastVC,
            bottomOffset: toast.bottomOffset,
            placement: placement(for: toast, from: target),
            userDismiss: { [weak self] in self?.dismissToast(.presentation(toastID), byUser: true) }
        )

        containerVC.dismissCompletion = { [weak self] in
            self?.toastDidDismiss(id: toastID)
        }

        let toastWindow = ToastWindow(windowScene: target.windowScene)
        toastWindow.touchChange = { [weak self] isTouching in
            guard self?.presentationState.presentationID == toastID else { return }
            self?.timer?.setHeld(isTouching, by: .touch)
        }
        toastWindow.rootViewController = containerVC
        toastWindow.makeKeyAndVisible()

        currentToastWindow = toastWindow
        currentContainerVC = containerVC
        currentToastVC = toastVC
        observeHoldEnds()
        announce(toast, contentID: contentID)
    }

    /// Reads the toast to VoiceOver, which doesn't read a toast that shows away from its focus.
    private func announce(_ toast: Toast, contentID: UUID) {
        guard UIAccessibility.isVoiceOverRunning else { return }
        // Waits out the focus move of a screen change that often comes with a toast, like a menu closing, which
        // would cut the announcement off. A toast replaced in the meantime is announced only as the latest.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
            // Skips a toast that's leaving, or that VoiceOver's focus already reads.
            guard let self, presentationState.canReplace, presentationState.contentID == contentID,
                  timer?.isHeld(by: .voiceOverFocus) != true
            else {
                return
            }
            // Interrupts what VoiceOver is saying, including the announcement of a toast this one replaced.
            let announcement = NSAttributedString(
                string: toast.voiceOverAnnouncement,
                attributes: [.accessibilitySpeechQueueAnnouncement: false]
            )
            UIAccessibility.post(notification: .announcement, argument: announcement)
        }
    }

    /// Ends the holds whose end the toast won't hear of: VoiceOver's focus when VoiceOver turns off, like with
    /// the accessibility shortcut, and a finger on it when the app resigns active, like when the device locks.
    private func observeHoldEnds() {
        stopObservingHoldEnds()
        let center = NotificationCenter.default
        holdEndObservers = [
            center.addObserver(forName: UIAccessibility.voiceOverStatusDidChangeNotification, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated {
                    guard !UIAccessibility.isVoiceOverRunning else { return }
                    self?.timer?.setHeld(false, by: .voiceOverFocus)
                }
            },
            center.addObserver(forName: UIApplication.willResignActiveNotification, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.currentToastWindow?.endTouches()
                }
            },
        ]
    }

    private func stopObservingHoldEnds() {
        for observer in holdEndObservers {
            NotificationCenter.default.removeObserver(observer)
        }
        holdEndObservers = []
    }

    private func placement(for toast: Toast, from target: ToastTarget) -> (UIWindow, _ toastWidth: CGFloat) -> CGFloat {
        { [weak self] window, toastWidth in
            self?.bottomOffset(for: toast, toastWidth: toastWidth, from: target, in: window) ?? toast.bottomOffset
        }
    }

    /// Where `toast` sits above its window's bottom edge to clear the bars at the bottom: `target`'s screen's
    /// bars, like a tab bar, and the bars that keep toasts above them, like the reader's audio bar.
    private func bottomOffset(for toast: Toast, toastWidth: CGFloat, from target: ToastTarget, in window: UIWindow) -> CGFloat {
        let snapshot = ToastAvoidingBars.snapshot(in: window)
        // The screen showing the toast can be sliding in or out, like an editor closing after saving.
        let shownFrom = target.view?.nearestViewController.map { [$0] } ?? []
        screenFollower.followTransitions(of: snapshot.barScreens + snapshot.screensAbove + shownFrom)
        screenFollower.followViews(of: snapshot.screensAbove + shownFrom)
        let placement = ToastPlacement(
            windowSize: window.bounds.size,
            windowSafeAreaInsets: window.safeAreaInsets,
            toastWidth: toastWidth,
            screenBarsHeight: target.currentScreenBarsHeight,
            bars: snapshot.bars
        )
        let spacing = UIFontMetrics.default.scaledValue(for: 8, compatibleWith: window.traitCollection)
        return placement.bottomOffset(toastOffset: toast.bottomOffset, spacing: spacing)
    }

    private func toastDidDismiss(id: UUID) {
        guard presentationState.didDismiss(presentationID: id) else { return }
        currentToastWindow?.isHidden = true
        currentToastWindow = nil
        screenFollower.stop()
        stopObservingHoldEnds()
        currentContainerVC = nil
        currentToastVC = nil
        timer?.cancel()
        timer = nil
        queue.removeShowing()
        displayNextToast()
    }

    /// Dismisses the toast once, however many of its swipe, VoiceOver dismiss, action and timeout ask to.
    private func dismissToast(_ dismissal: ToastPresentationState.Dismissal, byUser: Bool = false) {
        DispatchQueue.main.async {
            self.performDismissal(dismissal, byUser: byUser)
        }
    }

    private func performDismissal(_ dismissal: ToastPresentationState.Dismissal, byUser: Bool = false) {
        guard presentationState.startDismissal(dismissal) else { return }
        if byUser {
            queue.showing?.toast.onUserDismiss?()
        }
        currentContainerVC?.dismissToast()
    }
}

extension ToastPresenter {
    /// Shows `toast` in `view`'s window, lifted above the bars at the bottom of `view`'s screen, like a tab bar,
    /// and the bars that keep toasts above them, like the reader's audio bar.
    public func showToast(_ toast: Toast, from view: UIView) {
        guard let windowScene = view.window?.windowScene else {
            logger.error("Failed to obtain windowScene")
            return
        }
        let target = ToastTarget(windowScene: windowScene, view: view, screenBarsHeight: view.bottomBarsHeight)
        showToast(toast, in: target)
    }
}

private extension UIView {
    /// How far the bars at the bottom of this view's screen, like a tab bar, reach above the window's bottom edge.
    var bottomBarsHeight: CGFloat {
        let screenView = sequence(first: self, next: \.superview).first { $0.next is UIViewController }
        guard let window, let screenView else {
            return 0
        }
        return ToastPlacement.screenBarsHeight(
            windowHeight: window.bounds.height,
            windowBottomInset: window.safeAreaInsets.bottom,
            screenBottom: screenView.convert(screenView.bounds, to: window).maxY,
            screenBottomInset: screenView.safeAreaInsets.bottom
        )
    }
}
