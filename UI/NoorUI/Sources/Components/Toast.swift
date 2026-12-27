//
//  Toast.swift
//
//
//  Created by Mohamed Afifi on 2024-09-22.
//

// MARK: - Toast

import Foundation
import Localization
import SwiftUI
import UIKit
import UIx

public struct ToastAction {
    // MARK: Lifecycle

    public init(title: String, appearance: Appearance = .accent, handler: @escaping () -> Void) {
        self.title = title
        self.appearance = appearance
        self.handler = handler
    }

    // MARK: Public

    public enum Appearance {
        /// A capsule filled with the app tint.
        case accent
        /// The compact Quran ID button, showing `title` beside the mark.
        case quranID
    }

    public let title: String
    public let appearance: Appearance
    public let handler: () -> Void

    // MARK: Internal

    /// The name VoiceOver reads for the button.
    var accessibilityTitle: String {
        switch appearance {
        case .accent: title
        case .quranID: QuranIDButtonLabel.accessibilityTitle
        }
    }
}

public struct Toast: Identifiable {
    // MARK: Lifecycle

    public init(
        _ message: MultipartText,
        subtitle: MultipartText? = nil,
        icon: Icon? = nil,
        action: ToastAction? = nil,
        onUserDismiss: (() -> Void)? = nil,
        bottomOffset: CGFloat = 40
    ) {
        self.message = message
        self.subtitle = subtitle
        self.icon = icon
        self.action = action
        self.onUserDismiss = onUserDismiss
        self.bottomOffset = bottomOffset
    }

    // MARK: Public

    public struct Icon {
        // MARK: Lifecycle

        /// - Parameter color: The symbol color; `nil` uses the label color. Pass one only when it carries meaning,
        ///   like a reading bookmark slot.
        public init(_ systemImage: NoorSystemImage, color: Color? = nil) {
            self.systemImage = systemImage
            self.color = color
        }

        // MARK: Internal

        let systemImage: NoorSystemImage
        let color: Color?
    }

    /// Identifies this toast, and its copies, to `ToastPresenter.dismissToast(withID:)`.
    public let id = UUID()
    public let message: MultipartText
    public let subtitle: MultipartText?
    public let icon: Icon?
    public let action: ToastAction?
    /// Runs once when the user dismisses the toast with a swipe or VoiceOver's dismiss action, not when it times out or its action runs.
    public let onUserDismiss: (() -> Void)?
    /// How far the toast sits above the window's bottom edge, unless it's raised to clear the bars at the bottom.
    public let bottomOffset: CGFloat

    /// Longer with a subtitle to read or an action to reach.
    public var duration: TimeInterval {
        if subtitle != nil {
            return 4
        }
        if action != nil {
            return 3
        }
        return 2
    }

    // MARK: Internal

    /// How long a toast shows at least while VoiceOver runs, to hear it out and reach its action.
    static let minimumVoiceOverDuration: TimeInterval = 10

    /// Toasts that replace each other rather than queue, so only the latest shows.
    enum ReplacementGroup {
        /// Setting, moving, clearing, or deleting a reading bookmark, whose Undo belongs to the latest change.
        case readingBookmark
        /// Deleting a note, whose Undo belongs to the latest delete.
        case note
    }

    var replacementGroup: ReplacementGroup?

    /// What VoiceOver announces when the toast shows: its text as VoiceOver reads it, then its button's name.
    var voiceOverAnnouncement: String {
        let buttonName = action.map { lFormat("accessibility.toast.action", $0.accessibilityTitle) }
        return [message.accessibilityText, subtitle?.accessibilityText, buttonName]
            .compactMap { $0 }
            .joined(separator: l("list.separator"))
    }

    func duration(isVoiceOverRunning: Bool) -> TimeInterval {
        isVoiceOverRunning ? max(duration, Self.minimumVoiceOverDuration) : duration
    }

    func replaces(_ other: Toast) -> Bool {
        replacementGroup != nil && replacementGroup == other.replacementGroup
    }
}

final class ToastHostingController: UIHostingController<ToastView> {
    // MARK: Lifecycle

    init(
        toast: Toast,
        dismiss: @escaping () -> Void,
        userDismiss: @escaping () -> Void,
        voiceOverFocusChange: @escaping (Bool) -> Void
    ) {
        super.init(rootView: ToastView(
            toast: toast,
            dismiss: dismiss,
            userDismiss: userDismiss,
            voiceOverFocusChange: voiceOverFocusChange
        ))
        view.backgroundColor = .clear
    }

    @available(*, unavailable)
    @objc
    dynamic required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: Internal

    /// Shows `toast` in place of the showing one, without animating it out and in.
    func replaceToast(with toast: Toast, dismiss: @escaping () -> Void) {
        rootView = ToastView(
            toast: toast,
            dismiss: dismiss,
            userDismiss: rootView.userDismiss,
            voiceOverFocusChange: rootView.voiceOverFocusChange
        )
        // The new content can gain or lose lines, like a subtitle.
        view.invalidateIntrinsicContentSize()
    }
}

final class ToastContainerViewController: UIViewController {
    // MARK: Lifecycle

    /// - Parameters:
    ///   - bottomOffset: Where the toast sits above the window's bottom edge before it's placed in a window.
    ///   - placement: Where the toast, given its view's width, sits above the bottom edge of the window it's in,
    ///     read when it shows and whenever the bars it clears change.
    init(
        toastViewController: UIViewController,
        bottomOffset: CGFloat,
        placement: @escaping (UIWindow, _ toastWidth: CGFloat) -> CGFloat,
        userDismiss: @escaping () -> Void
    ) {
        self.toastViewController = toastViewController
        self.bottomOffset = bottomOffset
        self.placement = placement
        self.userDismiss = userDismiss
        super.init(nibName: nil, bundle: nil)
        modalPresentationStyle = .overFullScreen
        modalTransitionStyle = .crossDissolve
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: Internal

    class PassThroughView: UIView {
        // Allow touches to pass through except for the ToastView
        override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
            let hitView = super.hitTest(point, with: event)
            if hitView === self || hitView == nil {
                return nil
            }
            return hitView
        }
    }

    var dismissCompletion: (() -> Void)?
    /// Read when the toast shows and whenever the bars it clears change.
    var placement: (UIWindow, _ toastWidth: CGFloat) -> CGFloat

    override var childForStatusBarHidden: UIViewController? { appScreen }
    override var childForStatusBarStyle: UIViewController? { appScreen }
    override var childForHomeIndicatorAutoHidden: UIViewController? { appScreen }

    /// The screen that sets the status bar and home indicator in the app's window among `windows`, as if
    /// the toast weren't there: its root, or the last screen presented over it that takes them over.
    static func appScreen(in windows: [UIWindow]) -> UIViewController? {
        let appWindow = windows.last { !($0 is ToastWindow) && !$0.isHidden && $0.windowLevel == .normal }
        guard let root = appWindow?.rootViewController else {
            return nil
        }
        return sequence(first: root, next: \.presentedViewController)
            .filter { $0 === root || $0.modalPresentationStyle == .fullScreen || $0.modalPresentationCapturesStatusBarAppearance }
            .last
    }

    override func loadView() {
        view = PassThroughView()
    }

    override func viewDidLoad() {
        super.viewDidLoad()

        // Allow touches outside the toast to pass through
        view.backgroundColor = .clear

        // Add the toast view controller as a child
        addChild(toastViewController)
        view.addAutoLayoutSubview(toastViewController.view)

        // Setup constraints
        toastViewController.view.centerXAnchor.constraint(equalTo: view.safeAreaLayoutGuide.centerXAnchor).isActive = true
        toastWidthConstraint.isActive = true
        setUpHideToastConstraints()

        toastViewController.didMove(toParent: self)

        // Add a swipe down gesture recognizer for manual dismissal
        let swipeGesture = UISwipeGestureRecognizer(target: self, action: #selector(handleSwipeDown))
        swipeGesture.direction = .down
        toastViewController.view.addGestureRecognizer(swipeGesture)

        let panGesture = UIPanGestureRecognizer(target: self, action: #selector(handlePanPanGesture(_:)))
        toastViewController.view.addGestureRecognizer(panGesture)
    }

    override func viewWillLayoutSubviews() {
        super.viewWillLayoutSubviews()
        // Only as wide as the toast gets in the safe area, so touches beside it pass through.
        let width = view.bounds.inset(by: view.safeAreaInsets).width
        let toastSize = toastViewController.view.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude))
        // Wrapped text can round up past the width.
        toastWidthConstraint.constant = min(toastSize.width, width)
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        showToast()
    }

    func showToast() {
        // Sizes the toast before it's placed, and so the animation only moves it.
        view.layoutIfNeeded()
        if let window = view.window {
            bottomOffset = placement(window, toastViewController.view.frame.width)
        }
        isShown = true
        setUpShowToastConstraints()

        // Animate the toast into view
        NoorAnimation.animate {
            self.view.layoutIfNeeded()
        }
    }

    /// Moves the shown toast to clear the bars at the bottom as they move, show or hide.
    func updatePlacement() {
        guard isShown, let window = view.window else {
            return
        }
        let offset = placement(window, toastViewController.view.frame.width)
        guard abs(offset - bottomOffset) > 0.5 else {
            return
        }
        bottomOffset = offset
        moveToBottomOffset()
    }

    func dismissToast(completion: (() -> Void)? = nil) {
        isShown = false
        setUpHideToastConstraints()

        // Animate the toast out of view.
        NoorAnimation.animate {
            self.view.layoutIfNeeded()
        } completion: {
            self.toastViewController.willMove(toParent: nil)
            self.toastViewController.view.removeFromSuperview()
            self.toastViewController.removeFromParent()
            self.dismiss(animated: false) {
                self.dismissCompletion?()
                completion?()
            }
        }
    }

    // MARK: Private

    private let toastViewController: UIViewController
    private let userDismiss: () -> Void
    private var bottomOffset: CGFloat
    /// Whether the toast is on screen, from when it starts showing until it starts dismissing.
    private var isShown = false
    private var isDragging = false
    private var isMoving = false
    private lazy var toastWidthConstraint = toastViewController.view.widthAnchor.constraint(equalToConstant: 0)

    private var activeConstraint: NSLayoutConstraint? {
        didSet {
            oldValue?.isActive = false
            activeConstraint?.isActive = true
        }
    }

    /// Read when UIKit asks, since the app's screens change while the toast shows.
    private var appScreen: UIViewController? {
        Self.appScreen(in: viewIfLoaded?.window?.windowScene?.windows ?? [])
    }

    private func setUpShowToastConstraints() {
        activeConstraint = view.bottomAnchor.constraint(equalTo: toastViewController.view.bottomAnchor, constant: bottomOffset)
    }

    private func setUpHideToastConstraints() {
        activeConstraint = view.bottomAnchor.constraint(equalTo: toastViewController.view.topAnchor)
    }

    /// Animates the shown toast to `bottomOffset`. A bar that moves every frame, like one in a sheet being
    /// dragged between detents, doesn't restart the move: the toast catches up when the move ends.
    private func moveToBottomOffset() {
        // A drag moves the toast from the new offset when it next changes.
        guard isShown, !isDragging, !isMoving else {
            return
        }
        guard let constraint = activeConstraint, abs(constraint.constant - bottomOffset) > 0.5 else {
            return
        }
        constraint.constant = bottomOffset
        isMoving = true
        NoorAnimation.animate {
            self.view.layoutIfNeeded()
        } completion: {
            self.isMoving = false
            self.moveToBottomOffset()
        }
    }

    @objc
    private func handleSwipeDown() {
        userDismiss()
    }

    @objc
    private func handlePanPanGesture(_ gesture: UIPanGestureRecognizer) {
        let translation = gesture.translation(in: gesture.view)

        switch gesture.state {
        case .changed:
            isDragging = true
            // Move the view with the pan gesture
            if translation.y > 0 { // Allow dragging only downward
                activeConstraint?.constant = bottomOffset - translation.y
            }
        case .ended:
            isDragging = false
            guard isShown else {
                return
            }
            if translation.y > bottomOffset {
                userDismiss()
            } else {
                showToast()
            }
        case .cancelled, .failed:
            isDragging = false
            if isShown {
                showToast()
            }
        default:
            break
        }
    }
}

final class ToastWindow: UIWindow {
    // MARK: Lifecycle

    override init(windowScene: UIWindowScene) {
        super.init(windowScene: windowScene)
        windowLevel = UIWindow.Level.statusBar + 1
        backgroundColor = .clear
        // A new window inherits neither the app tint nor the user's appearance.
        tintColor = AppIconAccent.current.color
        overrideUserInterfaceStyle = ThemeService.shared.userInterfaceStyle
        isHidden = false
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: Internal

    /// Called as the first finger lands on the toast and the last lifts, or `endTouches()` ends them.
    var touchChange: ((Bool) -> Void)?

    // Allow touches to pass through except for the ToastView
    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        let hitView = super.hitTest(point, with: event)
        if hitView === self || hitView == nil {
            return nil
        }
        return hitView
    }

    /// Watches touches without taking part in the toast's gestures or its action's. The clear margins beside
    /// the toast count too, since its hosting view includes them.
    override func sendEvent(_ event: UIEvent) {
        super.sendEvent(event)
        guard event.type == .touches else {
            return
        }
        let touches = event.touches(for: self) ?? []
        let isTouching = touches.contains { $0.phase != .ended && $0.phase != .cancelled }
        guard isTouching != self.isTouching else {
            return
        }
        self.isTouching = isTouching
        touchChange?(isTouching)
    }

    /// For touches whose lift the window won't deliver, like a finger on the toast as the app resigns active.
    func endTouches() {
        guard isTouching else {
            return
        }
        isTouching = false
        touchChange?(false)
    }

    // MARK: Private

    private var isTouching = false
}
