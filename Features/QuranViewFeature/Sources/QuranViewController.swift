//
//  QuranViewController.swift
//  Quran
//
//  Created by Mohamed Afifi on 4/28/16.
//
//  Quran for iOS is a Quran reading application for iOS.
//  Copyright (C) 2017  Quran.com
//
//  This program is free software: you can redistribute it and/or modify
//  it under the terms of the GNU General Public License as published by
//  the Free Software Foundation, either version 3 of the License, or
//  (at your option) any later version.
//
//  This program is distributed in the hope that it will be useful,
//  but WITHOUT ANY WARRANTY; without even the implied warranty of
//  MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
//  GNU General Public License for more details.
//

import AudioBannerFeature
import Combine
import Crashing
import Localization
import NoorUI
import QuranContentFeature
import QuranKit
import QuranLocalization
import QuranTextKit
import SwiftUI
import Timing
import UIKit
import UIx
import VLogging

class QuranViewController: BaseViewController, QuranViewDelegate,
    QuranPresentable, PopoverPresenterDelegate, ForcedNavigationBarVisibilityController
{
    // MARK: Lifecycle

    init(interactor: QuranInteractor) {
        self.interactor = interactor
        super.init(nibName: nil, bundle: nil)
        interactor.presenter = self
        interactor.start()
        hidesBottomBarWhenPushed = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: Internal

    let interactor: QuranInteractor

    var pagesView: UIView { quranView!.contentView! }

    var readerWindow: ReaderWindow? {
        guard let window = view.window else {
            return nil
        }
        let traits = window.traitCollection
        return ReaderWindow(
            size: window.bounds.size,
            isRegularWidth: traits.horizontalSizeClass == .regular,
            isRegularHeight: traits.verticalSizeClass == .regular,
            isPhone: traits.userInterfaceIdiom == .phone
        )
    }

    // MARK: - View hierarchy

    /// The navigation controller's bar shows only as the rail, in a vertical bar like iPhone Duo's.
    var navigationBarHidden: Bool { !rail.isShown }

    override var prefersHomeIndicatorAutoHidden: Bool {
        prefersStatusBarHidden
    }

    override var prefersStatusBarHidden: Bool {
        // hide if it is compact size or status bar is shown
        statusBarHidden || traitCollection.containsTraits(in: UITraitCollection(verticalSizeClass: .compact))
    }

    override var preferredStatusBarUpdateAnimation: UIStatusBarAnimation {
        .fade
    }

    /// Follows the window's interface style, which the theme sets: dark for Quiet or the Dark appearance, light for
    /// the Light appearance, and the system's otherwise. On iOS 17 `.default` kept the old style after it changed.
    override var preferredStatusBarStyle: UIStatusBarStyle {
        traitCollection.userInterfaceStyle == .dark ? .lightContent : .darkContent
    }

    override func loadView() {
        view = QuranView()
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        // Set initial background color while the pages are being loaded, no need to listen for updates.
        view.backgroundColor = ThemeService.shared.themeStyle.backgroundColor
        quranView?.navigationItem.largeTitleDisplayMode = .never
        quranView?.delegate = self

        if #unavailable(iOS 26.0) {
            quranView?.navigationItem.titleView = TwoLineNavigationTitleView(
                firstLineFont: .boldSystemFont(ofSize: 15),
                secondLineFont: .systemFont(ofSize: 15, weight: .light)
            )
        }

        let backImage: UIImage?
        backImage = NoorSystemImage.navigateBack.uiImage

        quranView?.navigationItem.leftBarButtonItem = UIBarButtonItem(
            image: backImage,
            style: .plain,
            target: self,
            action: #selector(backTapped)
        )

        setupContentStatus()
        if #available(iOS 17.0, *) {
            var traits: [UITrait] = [UITraitVerticalSizeClass.self]
            if #available(iOS 27.1, *) {
                traits += UITraitCollection.systemTraitsAffectingVerticalBarEdge
            }
            registerForTraitChanges(traits) { (self: Self, _: UITraitCollection) in
                self.updateContentVerticalBarContent()
            }
            registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (self: Self, _: UITraitCollection) in
                self.setNeedsStatusBarAppearanceUpdate()
            }
        }
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        guard #unavailable(iOS 17.0) else { return }
        if traitCollection.userInterfaceStyle != previousTraitCollection?.userInterfaceStyle {
            setNeedsStatusBarAppearanceUpdate()
        }
    }

    override func viewWillTransition(to size: CGSize, with coordinator: UIViewControllerTransitionCoordinator) {
        super.viewWillTransition(to: size, with: coordinator)
        rail.viewWillTransition()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        crashContext.setScreen("quran")
        UIApplication.shared.isIdleTimerDisabled = true
        // Before the bars update, so the previous screen's bar doesn't hide and come back as the rail.
        rail.update()
        rail.applyVisibility(animated: animated)
        setOuterTabBarHiddenForIOS26(true, animated: animated)
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        crashContext.clearActiveList(owner: "quran_translation")
        navigationController?.setNavigationBarHidden(false, animated: animated)
        if rail.isActive {
            navigationController?.setToolbarHidden(true, animated: animated)
        }
        setOuterTabBarHiddenForIOS26(false, animated: animated)
        decidesStatusBar = false
        updateContentVerticalBarContent()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        decidesStatusBar = true
        updateContentVerticalBarContent()
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        UIApplication.shared.isIdleTimerDisabled = false
    }

    // MARK: - Content Status

    func setupContentStatus() {
        interactor.$contentStatus
            .receive(on: DispatchQueue.main)
            .sink { [weak self] in self?.updateContentStatus($0) }
            .store(in: &cancellables)
    }

    func hideBars() {
        setBarsHidden(true)
    }

    func refreshBarScrollEdgeInteractions() {
        quranView?.refreshScrollEdgeInteractions()
    }

    func startHiddenBarsTimer() {
        // increate the timer duration to give existing users the time to see the new buttons
        barsTimer = Timer(interval: 5) { [weak self] in
            if self?.presentedViewController == nil {
                self?.setBarsHidden(true)
            }
        }
    }

    // MARK: - Quran View Delegate

    func onQuranViewTapped(_ quranView: QuranView) {
        if interactor.contentStatus == nil && quranView.contentView != nil {
            setBarsHidden(!statusBarHidden)
        }
    }

    func canTogglePlayPause(in quranView: QuranView) -> Bool {
        interactor.canTogglePlayPause
    }

    func onQuranViewPlayPauseKeyPressed(_ quranView: QuranView) {
        interactor.togglePlayPauseFromKeyboard()
    }

    // MARK: - View Controllable

    func shareText(
        _ lines: [String],
        in sourceView: UIView,
        at point: CGPoint,
        completion: @escaping (UIActivity.ActivityType?, Bool) -> Void
    ) {
        let activityViewController = UIActivityViewController(activityItems: lines, applicationActivities: nil)
        activityViewController.setCompletionWhenDone(completion)
        if let sharePresentationController = activityViewController.popoverPresentationController {
            sharePresentationController.sourceView = sourceView
            sharePresentationController.sourceRect = CGRect(x: point.x, y: point.y, width: 1, height: 1)
        }
        present(activityViewController, animated: true, completion: nil)
    }

    func presentWordPointer(_ viewController: UIViewController) {
        addChild(viewController)
        quranView?.addWordPointerView(viewController.view)
        viewController.didMove(toParent: self)
    }

    func dismissWordPointer(_ viewController: UIViewController) {
        removeChild(viewController)
    }

    func presentMoreMenu(_ viewController: UIViewController) {
        rail.presentPopover(viewController, from: .more, ownBarItem: moreNavigationButton)
    }

    func presentTranslationsSelection(_ viewController: UIViewController) {
        let translationsNavigationController = TranslationsSelectionNavigationController(rootViewController: viewController)
        viewController.navigationItem.leftBarButtonItem = NavigationBarButton.close { [weak self] in
            self?.onTranslationsSelectionDoneTapped()
        }
        present(translationsNavigationController, animated: true, completion: nil)
    }

    func presentAudioBanner(_ audioBanner: UIViewController, toolbarItems: AudioToolbarItems) {
        rail.audioToolbarItems = toolbarItems
        addChild(audioBanner)
        quranView?.addAudioBannerView(audioBanner.view)
        audioBanner.didMove(toParent: self)
        quranView?.setAudioBarHidden(false)
    }

    func presentAyahMenu(_ viewController: UIViewController, in sourceView: UIView, at point: CGPoint) {
        ayahMenuViewController = viewController
        popoverPresenter.present(
            presenting: self,
            presented: viewController,
            pointingTo: sourceView,
            at: CGRect(x: point.x, y: point.y, width: 1, height: 1),
            permittedArrowDirections: []
        )
    }

    #if QURAN_SYNC
    func showToast(_ toast: Toast) {
        ToastPresenter.shared.showToast(toast, from: view)
    }

    func presentReadingBookmarkMenu(_ viewController: UIViewController, in sourceView: UIView, at rect: CGRect) {
        popoverPresenter.present(
            presenting: self,
            presented: viewController,
            pointingTo: sourceView,
            at: rect,
            permittedArrowDirections: []
        )
    }

    func presentBookmarkAyahs(_ viewController: UIViewController) {
        presentPageSheet(viewController)
    }

    func presentAyahNotes(_ viewController: UIViewController) {
        presentPageSheet(viewController)
    }

    private func presentPageSheet(_ viewController: UIViewController) {
        if let sheet = viewController.sheetPresentationController {
            sheet.detents = [.medium(), .large()]
            sheet.prefersGrabberVisible = true
        }
        present(viewController, animated: true)
    }
    #endif

    func presentQuranContent(_ viewController: ContentViewController) {
        contentViewController = viewController
        updateContentVerticalBarContent()
        addContent(viewController)
    }

    func presentTranslatedVerse(_ viewController: UIViewController, didDismiss: @escaping () -> Void) {
        if let sheet = viewController.sheetPresentationController {
            sheet.detents = [.medium(), .large()]
            sheet.prefersGrabberVisible = true
        }
        if let navigationController = viewController as? UINavigationController {
            navigationController.visibleViewController?.navigationItem.leftBarButtonItem = NavigationBarButton.close { [weak self] in
                self?.dismiss(animated: true)
            }
        }
        presentationsMonitor.monitor(viewController, actions: .init(didDismiss: { _ in
            didDismiss()
        }))
        present(viewController, animated: true)
    }

    override func dismiss(animated flag: Bool, completion: (() -> Void)? = nil) {
        if let presentedViewController {
            presentationsMonitor.dismiss(presentedViewController)
        }
        super.dismiss(animated: flag, completion: completion)
    }

    override func presentationWasDropped(_ viewController: UIViewController) {
        // Undo what the presentation set up: a monitored sheet's dismissal handler clears its
        // highlight, and the ayah menu's highlight is cleared like a dismissed popover's.
        presentationsMonitor.dismiss(viewController)
        if viewController === ayahMenuViewController {
            interactor.didDismissPopover()
        }
    }

    func dismissPresentedViewController(completion: (() -> Void)?) {
        // The user may have already dismissed it, e.g. by tapping outside a popover.
        guard let presentedViewController else {
            completion?()
            return
        }
        // UIKit dismisses a popover that is still opening, so close it at once; one already closing needs nothing.
        guard let completion else {
            if !presentedViewController.isBeingDismissed {
                dismiss(animated: true)
            }
            return
        }
        // Still opening, or closing on its own, e.g. tapped outside while a note was being deleted: what `completion`
        // presents would be dropped, so wait for the transition to end. UIKit may still report it inside the
        // completion, so wait a turn.
        if presentedViewController.isBeingDismissed || presentedViewController.isBeingPresented {
            let coordinator = presentedViewController.transitionCoordinator ?? transitionCoordinator
            let queued = coordinator?.animate(alongsideTransition: nil) { [weak self] _ in
                DispatchQueue.main.async { self?.dismissPresentedViewController(completion: completion) }
            } ?? false
            if !queued {
                completion()
            }
            return
        }
        dismissToPresent(completion: completion)
    }

    func didDismissPopover() {
        interactor.didDismissPopover()
    }

    func setVisiblePages(_ pages: [Page]) {
        title = pages.map { $0.startSura.localizedName(withPrefix: true) }.joined(separator: l("list.separator.comma"))
        rail.updateTitle()
        updateTitle(pages)
        #if QURAN_SYNC
        dismissReadingBookmarkPopover(ifNotShowing: pages)
        #endif
    }

    #if QURAN_SYNC
    func updateReadingBookmark(_ button: ReaderReadingBookmarkButton) {
        let tap: @MainActor () -> Void = { [weak self] in
            self?.interactor.onReadingBookmarkButtonTapped()
        }
        let showAll: @MainActor () -> Void = { [weak self] in
            self?.interactor.onAllReadingBookmarksSelected()
        }
        readingBookmarkNavigationButton.configureReadingBookmark(button, tap: tap, showAll: showAll)
        rail.updateReadingBookmark(button, tap: tap, showAll: showAll)
        quranView?.navigationItem.setRightBarButtonItems(
            [moreNavigationButton, readingBookmarkNavigationButton],
            animated: false
        )
    }
    #else
    func updateBookmark(_ isBookmarked: Bool) {
        updateRightBarItems(animated: false, isBookmarked: isBookmarked)
    }
    #endif

    // MARK: Private

    private class TranslationsSelectionNavigationController: BaseNavigationController {}

    private var contentStatusView: UIHostingController<ContentStatusView>?

    private var cancellables: Set<AnyCancellable> = []
    private lazy var popoverPresenter = PhonePopoverPresenter(delegate: self)
    private let presentationsMonitor = PresentationsMonitor()
    private weak var ayahMenuViewController: UIViewController?
    private weak var contentViewController: ContentViewController?

    // MARK: - Navigation bars

    private var barsTimer: Timing.Timer?

    // MARK: - Navigation Bar

    private lazy var moreNavigationButton: UIBarButtonItem = {
        let button = UIBarButtonItem(
            image: NavigationBarButton.overflowImage,
            style: .plain,
            target: self,
            action: #selector(onMoreBarButtonTapped(_:))
        )
        button.accessibilityLabel = l("button.more")
        return button
    }()

    #if QURAN_SYNC
    /// Not private, for the extension in QuranViewController+ReadingBookmarkPopover.swift.
    lazy var readingBookmarkNavigationButton: UIBarButtonItem = .readingBookmark { [weak self] in
        self?.interactor.onReadingBookmarkButtonTapped()
    }

    /// Not private, for the extension in QuranViewController+ReadingBookmarkPopover.swift.
    var lastReadingBookmarkPopover = ReaderReadingBookmarkPopover()
    #endif

    /// Not private, for the extension in QuranViewController+ReadingBookmarkPopover.swift.
    lazy var rail: ReaderRail = .init(
        viewController: self,
        onMore: { [weak self] in self?.interactor.onMoreBarButtonTapped() },
        onBookmark: { [weak self] in
            #if QURAN_SYNC
            self?.interactor.onReadingBookmarkButtonTapped()
            #else
            self?.onBookmarkButtonTapped()
            #endif
        },
        onModeChange: { [weak self] isActive in
            self?.quranView?.showsControlsInSystemBars = isActive
            self?.rail.applyVisibility(animated: false)
            self?.updateContentVerticalBarContent()
        },
        onPopoverDismiss: { [weak self] in self?.interactor.didDismissPopover() }
    )

    private var titleView: TwoLineNavigationTitleView? { quranView?.navigationItem.titleView as? TwoLineNavigationTitleView }
    private var quranView: QuranView? {
        view as? QuranView
    }

    private var statusBarHidden = false {
        didSet {
            setNeedsStatusBarAppearanceUpdate()
            setNeedsUpdateOfHomeIndicatorAutoHidden()
        }
    }

    /// Whether the reader is the screen on top, which decides the status bar. During a back swipe the screen below
    /// decides it, and a cancelled swipe hands it back.
    private var decidesStatusBar = false

    /// Only windows with a vertical bar get the bars' state, so elsewhere bar toggles leave the pages alone.
    private var verticalBarContent: VerticalBarContent {
        guard decidesStatusBar, view.window?.traitCollection.hasVerticalBar == true else {
            return VerticalBarContent()
        }
        return VerticalBarContent(statusBarHidden: prefersStatusBarHidden, showsBarItems: rail.isShown)
    }

    private func stopBarHiddenTimer() {
        barsTimer?.cancel()
        barsTimer = nil
    }

    private func setOuterTabBarHiddenForIOS26(_ hidden: Bool, animated: Bool) {
        // On iPadOS 26, UIKit can leave the top tab bar visible despite hidesBottomBarWhenPushed.
        // Explicitly hiding the active tab bar works around that UIKit regression.
        guard #available(iOS 26.0, *) else { return }
        tabBarController?.setTabBarHidden(hidden, animated: animated)
    }

    @objc
    private func backTapped() {
        navigationController?.popViewController(animated: true)
    }

    private func updateContentStatus(_ newStatus: ContentStatusView.State?) {
        if let newStatus {
            if let contentStatusView {
                contentStatusView.rootView = ContentStatusView(state: newStatus)
            } else {
                let contentStatusView = UIHostingController(rootView: ContentStatusView(state: newStatus))
                self.contentStatusView = contentStatusView
                addContent(contentStatusView)
            }
        } else {
            if let contentStatusView {
                removeChild(contentStatusView)
            }
        }
    }

    private func setBarsHidden(_ hidden: Bool) {
        // remove the timer
        stopBarHiddenTimer()

        quranView?.setBarsHidden(hidden, animated: true)
        rail.setBarsHidden(hidden, animated: true)

        NoorAnimation.animate {
            self.statusBarHidden = hidden
        }
        updateContentVerticalBarContent()
    }

    private func updateContentVerticalBarContent() {
        contentViewController?.verticalBarContent = verticalBarContent
    }

    private func addContent(_ viewController: UIViewController) {
        addChild(viewController)
        quranView?.addContentView(viewController.view)
        viewController.didMove(toParent: self)
    }

    private func onTranslationsSelectionDoneTapped() {
        logger.info("Quran: translations selection dismissed")
        // UIKit ignores dismiss once a presentation is stuck mid-dismissal; record it in case
        // BaseViewController's present guard misses a path.
        if let presentedViewController, presentedViewController.isBeingDismissed,
           presentedViewController.transitionCoordinator == nil
        {
            crasher.recordError(PresentationError.stuckDismissal, reason: "Translations sheet dismissal is stuck")
        }
        dismiss(animated: true)
    }

    private func updateTitle(_ pages: [Page]) {
        if pages.isEmpty {
            if #available(iOS 26.0, *) {
                quranView?.navigationItem.attributedTitle = nil
                quranView?.navigationItem.subtitle = nil
            } else {
                titleView?.firstLine = ""
                titleView?.secondLine = ""
                titleView?.isAccessibilityElement = false
            }
            return
        }
        let suras = pages.map(\.startSura)
        let pageDescription = pages.localizedDescription()
        let sura = suras.min()!
        let suraReference: MultipartText = "\(sura: sura)"
        if #available(iOS 26.0, *) {
            quranView?.navigationItem.attributedTitle = AttributedString(
                suraReference.attributedString(ofSize: .subheadline)
            )
            quranView?.navigationItem.subtitle = pageDescription
        } else {
            // The navigation bar doesn't grow with the text, so the title stops growing before it overflows the bar.
            titleView?.firstLineAttributedText = suraReference.attributedString(
                ofSize: .subheadline,
                maximumContentSizeCategory: .extraExtraExtraLarge
            )
            titleView?.secondLine = pageDescription
            titleView?.isAccessibilityElement = true
            titleView?.accessibilityLabel = [suraReference.accessibilityText, pageDescription].joined(separator: l("list.separator"))
        }
    }

    #if !QURAN_SYNC
    private func updateRightBarItems(animated: Bool, isBookmarked: Bool) {
        let bookmark = UIBarButtonItem(image: nil, style: .plain, target: self, action: #selector(onBookmarkButtonTapped))
        bookmark.configurePageBookmark(isBookmarked: isBookmarked, defaultTintColor: nil)
        quranView?.navigationItem.setRightBarButtonItems([moreNavigationButton, bookmark], animated: animated)
        rail.updatePageBookmark(isBookmarked: isBookmarked)
    }
    #endif

    #if !QURAN_SYNC
    @objc
    private func onBookmarkButtonTapped() {
        Task {
            await interactor.toogleBookmark()
        }
    }
    #endif

    @objc
    private func onMoreBarButtonTapped(_ barButton: UIBarButtonItem) {
        interactor.onMoreBarButtonTapped()
    }
}

private enum PresentationError: Error {
    case stuckDismissal
}
