//
//  QuranInteractor.swift
//  Quran
//
//  Created by Afifi, Mohamed on 3/31/19.
//  Copyright © 2019 Quran.com. All rights reserved.
//

import Analytics
import AnnotationsService
import AudioBannerFeature
import AyahMenuFeature
import BookmarksFeature
import Combine
import FeaturesSupport
import HelpFeature
import MoreMenuFeature
import NoorUI
import NotesFeature
import QuranAnnotations
import QuranContentFeature
import QuranKit
import QuranText
import QuranTextKit
import ReadingBookmarkMenuFeature
import ReadingService
import TranslationService
import TranslationsFeature
import TranslationVerseFeature
import UIKit
import UIx
import VLogging
import WordPointerFeature
import WordTextService

@MainActor
protocol QuranPresentable: UIViewController {
    var pagesView: UIView { get }
    /// The reader's window, or `nil` while the reader isn't in one.
    var readerWindow: ReaderWindow? { get }

    func startHiddenBarsTimer()
    func hideBars()
    func refreshBarScrollEdgeInteractions()

    func setVisiblePages(_ pages: [Page])
    func updateReadingBookmark(_ button: ReaderReadingBookmarkButton)
    func showToast(_ toast: Toast)

    /// Presents the share sheet; `completion` runs once, when it is done, with the picked activity.
    func shareText(
        _ lines: [String],
        in sourceView: UIView,
        at point: CGPoint,
        completion: @escaping (UIActivity.ActivityType?, Bool) -> Void
    )

    func presentMoreMenu(_ viewController: UIViewController)
    func presentAyahMenu(_ viewController: UIViewController, in sourceView: UIView, at rect: CGRect)
    func presentReadingBookmarkPopover(
        _ popover: ReadingBookmarkBarMenuViewController,
        at pages: [Page],
        presented: @escaping () -> Void
    )
    var readingBookmarkPopover: ReadingBookmarkBarMenuViewController? { get }
    /// Returns whether it was showing or still opening. One already closing counts as closed, so a tap on the
    /// ribbon while it closes opens it again.
    @discardableResult
    func dismissReadingBookmarkPopover() -> Bool
    func presentReadingBookmarkMenu(_ viewController: UIViewController, in sourceView: UIView, at rect: CGRect)
    func presentAddReadingBookmark(_ viewController: UIViewController)
    /// Over the list, if it's still open, so its bookmarks can still be moved here.
    func presentReadingBookmarkLimit(_ alert: UIAlertController)
    func presentBookmarkAyahs(_ viewController: UIViewController)
    func presentAyahNotes(_ viewController: UIViewController)
    func presentTranslatedVerse(_ viewController: UIViewController, didDismiss: @escaping () -> Void)
    func presentAudioBanner(_ audioBanner: UIViewController, toolbarItems: AudioToolbarItems)
    func presentWordPointer(_ viewController: UIViewController)
    func presentQuranContent(_ viewController: ContentViewController)
    func presentTranslationsSelection(_ viewController: UIViewController)

    func dismissWordPointer(_ viewController: UIViewController)
    func dismissPresentedViewController(completion: (() -> Void)?)
}

@MainActor
final class QuranInteractor: WordPointerListener, ContentListener,
    MoreMenuListener, AudioBannerListener, AyahMenuListener
{
    struct Deps {
        let overlayService: VerseOverlayService
        let ayahMenuBuilder: AyahMenuBuilder
        let moreMenuBuilder: MoreMenuBuilder
        let helpBuilder: HelpBuilder
        let audioBannerBuilder: AudioBannerBuilder
        let wordPointerBuilder: WordPointerBuilder
        let contentBuilder: ContentBuilder
        let translationsSelectionBuilder: TranslationsListBuilder
        let translationVerseBuilder: TranslationVerseBuilder
        let resources: ReadingResourcesService
        let annotationsObserver: QuranAnnotationsObserver
        let analytics: AnalyticsLibrary
        let ayahNotesBuilder: AyahNotesBuilder
        let bookmarkAyahsBuilder: BookmarkAyahsBuilder
        let readingBookmarks: ReaderReadingBookmarks
    }

    // MARK: Lifecycle

    init(deps: Deps, input: QuranInput) {
        self.deps = deps
        self.input = input
        readingBookmarks = deps.readingBookmarks
        isWordPointerActive = WordTextPreferences.shared.isWordPointerActive
        logger.info("Quran: opening quran \(input)")
    }

    // MARK: Internal

    @Published var contentStatus: ContentStatusView.State?

    weak var presenter: QuranPresentable?

    /// Not private, for the extension in QuranInteractor+ReadingBookmarks.swift.
    let readingBookmarks: ReaderReadingBookmarks
    /// Not private, for the extension in QuranInteractor+ReadingBookmarks.swift.
    var analytics: AnalyticsLibrary { deps.analytics }

    // MARK: - Preferences

    var quranMode: QuranMode {
        contentStatePreferences.quranMode
    }

    // MARK: - Audio Banner

    var visiblePages: [Page] { contentViewModel?.visiblePages ?? [] }

    var canTogglePlayPause: Bool { audioBanner?.canTogglePlayPause ?? false }

    func togglePlayPauseFromKeyboard() {
        audioBanner?.togglePlayPauseFromKeyboard()
    }

    func start() {
        readingBookmarks.changes
            .receive(on: DispatchQueue.main) // sink after the bookmark and likely reading properties are updated
            .sink { [weak self] _ in self?.reloadPageBookmark() }
            .store(in: &cancellables)

        deps.annotationsObserver.start()

        contentStatePreferences.$quranMode
            .sink { [weak self] _ in self?.onQuranModeUpdated() }
            .store(in: &cancellables)

        deps.resources.publisher
            .receive(on: DispatchQueue.main)
            .sink { [weak self] status in
                switch status {
                case .downloading(let progress):
                    self?.contentStatus = .downloading(progress: progress)
                case .waitingForConnection(let progress):
                    self?.contentStatus = .waitingForConnection(progress: progress)
                case .error(let error):
                    self?.contentStatus = .error(error, retry: { [weak self] in
                        guard let self else { return }
                        contentStatus = .downloading(progress: 0)
                        Task {
                            await self.deps.resources.retry()
                        }
                    })
                case .ready:
                    self?.contentStatus = nil
                    self?.loadContent()
                }
            }
            .store(in: &cancellables)
    }

    // MARK: - Popover

    func didDismissPopover() {
        logger.info("Quran: dismiss popover")
        contentViewModel?.removeAyahMenuHighlight()
    }

    // MARK: - More Menu

    func onMoreBarButtonTapped() {
        logger.info("Quran: more bar button tapped")
        var state = MoreMenuControlsState()
        state.wordPointer = readingPreferences.reading.supportsWordPositions ? .conditional : .alwaysOff
        state.linePageDisplay = readingPreferences.reading == .indoPak ? .conditional : .alwaysOff
        // TODO: Enable vertical scrolling.
        state.verticalScrolling = .alwaysOff
        // Decide from the reader's window, which changes size when iPhone Duo folds or unfolds.
        let windowOptions = MoreMenuWindowOptions(window: presenter?.readerWindow)
        state.twoPages = windowOptions.twoPages
        state.orientation = windowOptions.orientation
        let model = MoreMenuModel(
            isWordPointerActive: isWordPointerActive,
            state: state,
            isRegularHeight: windowOptions.isRegularHeight,
            openHelp: { [weak self] topic in self?.openHelp(topic) }
        )
        let viewController = deps.moreMenuBuilder.build(withListener: self, model: model)
        presenter?.presentMoreMenu(viewController)
    }

    func onQuranModeUpdated() {
        let noTranslationsSelected = selectedTranslationsPreferences.selectedTranslationIds.isEmpty
        if quranMode == .translation, noTranslationsSelected {
            presentTranslationsSelection()
        }
    }

    func onTranslationsSelectionsTapped() {
        presentTranslationsSelection()
    }

    func highlightReadingAyah(_ ayah: AyahNumber?) {
        logger.info("Quran: highlight reading verse \(ayah?.nonLocalizedDescription ?? "nil")")
        contentViewModel?.highlightReadingAyah(ayah)
    }

    // MARK: - Ayah Menu

    func playAudio(_ from: AyahNumber, to: AyahNumber?, repeatVerses: Bool) {
        Task { @MainActor in // TODO: remove
            audioBanner?.play(from: from, to: to, repeatVerses: repeatVerses)
        }
    }

    func shareText(_ lines: [String], in sourceView: UIView, at point: CGPoint) {
        logger.info("Quran: share text")
        dismissAyahMenu()
        presenter?.dismissPresentedViewController { [weak self] in
            self?.presenter?.shareText(lines, in: sourceView, at: point) { activityType, completed in
                self?.deps.analytics.ayahShareActivity(activityType, completed: completed)
            }
        }
    }

    func showError(_ error: Error) {
        logger.info("Quran: show ayah menu error")
        contentViewModel?.removeAyahMenuHighlight()
        presenter?.dismissPresentedViewController { [weak self] in
            self?.presenter?.showErrorAlert(error: error)
        }
    }

    func showNotes(for verses: [AyahNumber], addingNewNote: Bool) async {
        logger.info("Quran: show ayah notes. Verses: \(verses.map(\.nonLocalizedDescription).joined(separator: ", "))")
        contentViewModel?.removeAyahMenuHighlight()
        presenter?.dismissPresentedViewController { [weak self] in
            guard let self else {
                return
            }
            let viewController = deps.ayahNotesBuilder.build(
                verses: verses,
                presentsNewNote: addingNewNote
            )
            presenter?.presentAyahNotes(viewController)
        }
    }

    func showCollectionEditor(for verses: [AyahNumber]) {
        logger.info("Quran: show bookmark editor. Verses: \(verses.map(\.nonLocalizedDescription).joined(separator: ", "))")
        contentViewModel?.removeAyahMenuHighlight()
        presenter?.dismissPresentedViewController { [weak self] in
            guard let self else {
                return
            }
            let viewController = deps.bookmarkAyahsBuilder.build(
                verses: verses,
                collections: deps.annotationsObserver.collections
            )
            presenter?.presentBookmarkAyahs(viewController)
        }
    }

    func showReadingBookmarkMenu(
        for ayah: AyahNumber,
        in sourceView: UIView,
        at rect: CGRect
    ) {
        let viewController = readingBookmarks.list(
            at: ayah,
            add: addReadingBookmark,
            undoFailed: readingBookmarkUndoFailed
        )
        contentViewModel?.removeAyahMenuHighlight()
        presenter?.dismissPresentedViewController { [weak self] in
            self?.presenter?.presentAyahMenu(viewController, in: sourceView, at: rect)
        }
    }

    func showTranslation(_ verses: [AyahNumber]) {
        guard let verse = verses.first else {
            return
        }

        let viewController = deps.translationVerseBuilder.build(
            startingVerse: verse,
            actions: .init(updateCurrentVerseTo: { [weak self] verse in
                self?.contentViewModel?.highlightTranslationVerse(verse)
            })
        )
        presenter?.dismissPresentedViewController {
            self.presenter?.presentTranslatedVerse(viewController) { [weak self] in
                self?.contentViewModel?.removeAyahMenuHighlight()
            }
        }
    }

    func presentAyahMenu(in sourceView: UIView, at rect: CGRect, verses: [AyahNumber]) {
        logger.info("Quran: present ayah menu, verses: \(verses.map(\.nonLocalizedDescription).joined(separator: ", "))")
        let colorHighlights = deps.overlayService.overlays.colorHighlights
        let bookmarkedVerses = Set(deps.annotationsObserver.collections.flatMap { collection in
            collection.bookmarks.map(\.ayah)
        })
        let input = AyahMenuInput(
            sourceView: sourceView,
            sourceRect: rect,
            verses: verses,
            notes: notesInteractingVerses(verses),
            highlightVerses: colorHighlights,
            bookmarkedVerses: bookmarkedVerses,
            readingBookmarks: readingBookmarks.loadedBookmarks
        )
        let ayahMenuViewController = deps.ayahMenuBuilder.build(withListener: self, input: input)
        presenter?.presentAyahMenu(ayahMenuViewController, in: sourceView, at: rect)
    }

    func dismissAyahMenu() {
        logger.info("Quran: dismiss ayah menu")
        presenter?.dismissPresentedViewController(completion: nil)
        contentViewModel?.removeAyahMenuHighlight()
    }

    // MARK: - Word Pointer

    func onWordPointerPanBegan() {
        presenter?.hideBars()
    }

    func word(at point: CGPoint) -> Word? {
        contentViewController?.word(at: point)
    }

    func highlightWord(_ word: Word?) {
        contentViewModel?.highlightWord(word)
    }

    func onIsWordPointerActiveUpdated(to isWordPointerActive: Bool) {
        self.isWordPointerActive = isWordPointerActive
        wordTextPreferences.isWordPointerActive = isWordPointerActive
        if isWordPointerActive {
            if let presenter {
                showWordPointer(referenceView: presenter.pagesView)
            }
        } else {
            hideWordPointer()
        }
    }

    func userWillBeginDragScroll() {
        logger.info("Quran: userWillBeginDragScroll")
        presenter?.hideBars()
    }

    func contentViewDidChangeVisiblePage() {
        presenter?.refreshBarScrollEdgeInteractions()
    }

    // MARK: Private

    private let readingPreferences = ReadingPreferences.shared
    private let contentStatePreferences = QuranContentStatePreferences.shared
    private let selectedTranslationsPreferences = SelectedTranslationsPreferences.shared
    private let wordTextPreferences = WordTextPreferences.shared

    private var deps: Deps
    private let input: QuranInput
    private var audioBanner: AudioBannerViewModel?
    private var cancellables: Set<AnyCancellable> = []
    private var isWordPointerActive: Bool
    private var wordPointer: WordPointerViewController?

    private var visiblePageCancellable: AnyCancellable?

    private var contentViewController: ContentViewController?

    /// Not private, for the extension in QuranInteractor+ReadingBookmarks.swift.
    private(set) var contentViewModel: ContentViewModel? {
        didSet {
            visiblePageCancellable = contentViewModel?.$pagesOnScreen
                .sink { [weak self] in self?.setVisiblePages($0) }
        }
    }

    private func setVisiblePages(_ pages: [Page]) {
        logger.info("Quran: set visible pages \(pages)")
        presenter?.setVisiblePages(pages)
        readingBookmarks.pagesShown(pages)
        showPageBookmarkIfNeeded(for: pages)
    }

    private func loadContent() {
        let (viewController, viewModel) = deps.audioBannerBuilder.build(withListener: self)
        audioBanner = viewModel
        presenter?.presentAudioBanner(viewController, toolbarItems: deps.audioBannerBuilder.buildToolbarItems(for: viewModel))

        (contentViewController, contentViewModel) = presentQuranContent(with: input)
        presenter?.startHiddenBarsTimer()
        restoreWordPointerIfNeeded()
    }

    private func restoreWordPointerIfNeeded() {
        guard isWordPointerActive, readingPreferences.reading.supportsWordPositions, let presenter else {
            return
        }
        showWordPointer(referenceView: presenter.pagesView)
    }

    /// Help opens over the page, so what asked for it closes first: the ••• menu, which is a popover, or
    /// Themes & Settings.
    private func openHelp(_ topic: HelpTopic) {
        presenter?.dismissPresentedViewController { [weak self] in
            guard let self, let presenter else {
                return
            }
            deps.helpBuilder.present(topic, from: presenter)
        }
    }

    private func presentTranslationsSelection() {
        presenter?.dismissPresentedViewController {
            let controller = self.deps.translationsSelectionBuilder.build()
            self.presenter?.presentTranslationsSelection(controller)
        }
    }

    private func notesInteractingVerses(_ verses: [AyahNumber]) -> [Note] {
        deps.annotationsObserver.notes(interacting: verses)
    }

    private func dismissWordPointer() {
        logger.info("Quran: dismiss word pointer")
        guard let viewController = wordPointer else {
            return
        }
        presenter?.dismissWordPointer(viewController)
        wordPointer = nil
    }

    private func showWordPointer(referenceView: UIView) {
        logger.info("Quran: show word pointer")
        presentWordPointerIfNeeded()
        wordPointer?.showWordPointer(referenceView: referenceView)
    }

    private func hideWordPointer() {
        logger.info("Quran: hide word pointer")
        wordPointer?.hideWordPointer { self.dismissWordPointer() }
    }

    private func presentWordPointerIfNeeded() {
        guard wordPointer == nil else {
            return
        }
        let viewController = deps.wordPointerBuilder.build(withListener: self)
        wordPointer = viewController
        presenter?.presentWordPointer(viewController)
    }

    // MARK: - Quran Content

    private func presentQuranContent(with input: QuranInput) -> (ContentViewController, ContentViewModel) {
        let (viewController, contentViewModel) = deps.contentBuilder.build(withListener: self, input: input)
        presenter?.presentQuranContent(viewController)
        return (viewController, contentViewModel)
    }

    // MARK: - Page Bookmark

    private func reloadPageBookmark() {
        logger.info("Quran: reloadPageBookmark")
        if !visiblePages.isEmpty {
            showPageBookmarkIfNeeded(for: visiblePages)
        }
    }

    private func showPageBookmarkIfNeeded(for pages: [Page]) {
        if let button = readingBookmarks.button(for: pages) {
            presenter?.updateReadingBookmark(button)
        }
    }
}
