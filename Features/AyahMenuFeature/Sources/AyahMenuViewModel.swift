//
//  AyahMenuViewModel.swift
//  Quran
//
//  Created by Afifi, Mohamed on 4/11/19.
//  Copyright © 2019 Quran.com. All rights reserved.
//

import Analytics
import AnnotationsService
import Crashing
import FeaturesSupport
import Localization
import NoorUI
import QuranAnnotations
import QuranAudioKit
import QuranKit
import QuranLocalization
import QuranTextKit
import UIKit
import Utilities
import VLogging

@MainActor
public protocol AyahMenuListener: AnyObject {
    func dismissAyahMenu()

    func playAudio(_ from: AyahNumber, to: AyahNumber?, repeatVerses: Bool)

    func shareText(_ lines: [String], in sourceView: UIView, at point: CGPoint)
    /// Dismisses the ayah menu and presents `error` to the user.
    func showError(_ error: Error)
    func showTranslation(_ verses: [AyahNumber])
    func showNotes(for verses: [AyahNumber], addingNewNote: Bool) async
    func showCollectionEditor(for verses: [AyahNumber])
    func showReadingBookmarkMenu(for ayah: AyahNumber, in sourceView: UIView, at rect: CGRect)
}

// MARK: - ViewModel

@MainActor
final class AyahMenuViewModel {
    struct Deps {
        let sourceView: UIView
        let sourceRect: CGRect
        let verses: [AyahNumber]
        let textRetriever: ShareableVerseTextRetriever
        let notes: [QuranAnnotations.Note]
        let analytics: AnalyticsLibrary
        let highlightService: MobileSyncAyahHighlightService
        let highlightVerses: [AyahNumber: HighlightColor]
        let bookmarkedVerses: Set<AyahNumber>
        /// Nil when the menu opens before they load.
        let readingBookmarks: ReadingBookmarks?
        let readingBookmarkService: MobileSyncReadingBookmarkService
        let readingBookmarkActions: ReadingBookmarkActions
        let showToast: (Toast) -> Void
        let quranContentStatePreferences = QuranContentStatePreferences.shared
    }

    // MARK: Lifecycle

    init(deps: Deps) {
        self.deps = deps
        readingBookmarks = deps.readingBookmarks
    }

    // MARK: Internal

    weak var listener: AyahMenuListener?

    var verses: [AyahNumber] { deps.verses }

    var selectedAyah: AyahNumber? {
        deps.verses.count == 1 ? deps.verses.first : nil
    }

    var title: MultipartText {
        "\(ayahRange: deps.verses[0] ... deps.verses[deps.verses.count - 1])"
    }

    var isTranslationView: Bool {
        deps.quranContentStatePreferences.quranMode == .translation
    }

    var playSubtitle: String {
        if deps.verses.count > 1 { // multiple verses selected
            return l("ayah.menu.selected-verses")
        }
        switch audioPreferences.audioEnd {
        case .juz: return l("ayah.menu.play-end-juz")
        case .sura: return l("ayah.menu.play-end-surah")
        case .page: return l("ayah.menu.play-end-page")
        case .quran: return l("ayah.menu.play-end-quran")
        case .quarter: return l("ayah.menu.play-end-quarter")
        case .hizb: return l("ayah.menu.play-end-hizb")
        }
    }

    var notesTitle: String {
        lFormat("ayah.menu.notes-count", deps.notes.count)
    }

    /// Whether any selected ayah is in Favorites or another collection.
    var isInCollection: Bool {
        !Set(deps.verses).isDisjoint(with: deps.bookmarkedVerses)
    }

    /// The color every selected ayah is highlighted in, or nil when their colors differ or some aren't highlighted.
    var selectedHighlightColor: HighlightColor? {
        let colors = deps.verses.map { deps.highlightVerses[$0] }
        guard let color = colors.first, colors.allSatisfy({ $0 == color }) else {
            return nil
        }
        return color
    }

    var isHighlighted: Bool {
        deps.verses.contains { deps.highlightVerses[$0] != nil }
    }

    /// Built on first read, when the menu is presented, so each presentation counts one view of the New badge.
    private(set) lazy var readingBookmarkState = makeReadingBookmarkState()

    /// Decided once so the row's title and its action agree.
    private lazy var suggestedReadingBookmark = makeSuggestedReadingBookmark()

    var repeatSubtitle: String {
        if deps.verses.count == 1 {
            return l("ayah.menu.selected-verse")
        }
        return l("ayah.menu.selected-verses")
    }

    var noteState: AyahMenuUI.NoteState {
        return deps.notes.isEmpty ? .noHighlight : .noted
    }

    /// Waits for the reading bookmarks when the menu opened before they loaded. Returns whether
    /// `readingBookmarkState` changed.
    func loadReadingBookmarks() async -> Bool {
        guard readingBookmarkState == .loading, let quran = selectedAyah?.quran else {
            return false
        }
        do {
            for try await bookmarks in deps.readingBookmarkService.readingBookmarksSequence(quran: quran) {
                readingBookmarks = bookmarks
                suggestedReadingBookmark = makeSuggestedReadingBookmark()
                readingBookmarkState = makeReadingBookmarkState()
                return true
            }
        } catch {
            if !error.isCancelled {
                crasher.recordError(error, reason: "Failed to load reading bookmarks for the Ayah menu")
            }
        }
        return false
    }

    // MARK: - Items & Actions

    func play() {
        logger.info("AyahMenu: play tapped. Verses: \(deps.verses.map(\.nonLocalizedDescription).joined(separator: ", "))")
        listener?.dismissAyahMenu()

        let verses = deps.verses
        let lastVerse = verses.count == 1 ? nil : verses.last
        listener?.playAudio(deps.verses[0], to: lastVerse, repeatVerses: false)
    }

    func repeatVerses() {
        logger.info("AyahMenu: repeat verses tapped. Verses: \(deps.verses.map(\.nonLocalizedDescription).joined(separator: ", "))")
        listener?.dismissAyahMenu()

        let verses = deps.verses
        listener?.playAudio(verses[0], to: verses.last, repeatVerses: true)
    }

    /// Highlights the selected ayahs in `color`, or only dismisses the menu when they already all are.
    func highlight(color: HighlightColor) async {
        guard !isUpdatingHighlight else {
            return
        }
        guard color != selectedHighlightColor else {
            logger.info("AyahMenu: highlight \(color) already set. Verses: \(deps.verses.map(\.nonLocalizedDescription).joined(separator: ", "))")
            listener?.dismissAyahMenu()
            return
        }
        logger.info("AyahMenu: highlight \(color). Verses: \(deps.verses.map(\.nonLocalizedDescription).joined(separator: ", "))")
        await updateHighlight(failureReason: "Failed to update highlights") { [deps] in
            try await deps.highlightService.setHighlight(color, for: deps.verses)
            deps.analytics.highlight(verses: deps.verses)
        }
    }

    func removeHighlight() async {
        guard !isUpdatingHighlight else {
            return
        }
        logger.info("AyahMenu: remove highlight. Verses: \(deps.verses.map(\.nonLocalizedDescription).joined(separator: ", "))")
        await updateHighlight(failureReason: "Failed to remove highlights") { [deps] in
            try await deps.highlightService.removeHighlight(for: deps.verses)
            deps.analytics.unhighlight(verses: deps.verses)
        }
    }

    func bookmark() {
        logger.info("AyahMenu: bookmark tapped. Verses: \(deps.verses.map(\.nonLocalizedDescription).joined(separator: ", "))")
        listener?.showCollectionEditor(for: deps.verses)
    }

    func toggleReadingBookmark() async {
        guard let ayah = selectedAyah else {
            return
        }
        // Disabled until the bookmarks load, since a bookmark placed elsewhere would be replaced without an undo.
        guard let bookmark = suggestedReadingBookmark else {
            return
        }
        logger.info("AyahMenu: toggle reading bookmark \(bookmark.slot). Verses: \(ayah.nonLocalizedDescription)")
        listener?.dismissAyahMenu()
        do {
            let change = try await deps.readingBookmarkActions.toggle(
                bookmark,
                at: .ayah(ayah),
                naming: .likely,
                undoFailed: { [weak listener] in listener?.showError($0) }
            )
            deps.showToast(change.toast)
        } catch {
            if error.isCancelled {
                return
            }
            crasher.recordError(error, reason: "Failed to change reading bookmark from the Ayah menu")
            listener?.showError(error)
        }
    }

    func showReadingBookmarkMenu() {
        guard let ayah = selectedAyah else {
            return
        }
        logger.info("AyahMenu: show reading bookmark menu. Verses: \(deps.verses.map(\.nonLocalizedDescription).joined(separator: ", "))")
        listener?.showReadingBookmarkMenu(
            for: ayah,
            in: deps.sourceView,
            at: deps.sourceRect
        )
    }

    func editNote() async {
        logger.info("AyahMenu: show notes. Verses: \(deps.verses.map(\.nonLocalizedDescription).joined(separator: ", "))")
        await listener?.showNotes(for: deps.verses, addingNewNote: deps.notes.isEmpty)
    }

    func showTranslation() {
        logger.info("AyahMenu: showTranslation. Verses: \(deps.verses.map(\.nonLocalizedDescription).joined(separator: ", "))")
        listener?.showTranslation(deps.verses)
    }

    func share() async {
        logger.info("AyahMenu: share. Verses: \(deps.verses.map(\.nonLocalizedDescription).joined(separator: ", "))")
        do {
            let lines = try await retrieveSelectedAyahText()
            let withNewLines = lines.joined(separator: "\n")
            let point = CGPoint(x: deps.sourceRect.midX, y: deps.sourceRect.midY)
            listener?.shareText([withNewLines], in: deps.sourceView, at: point)
            deps.analytics.shareVerses(deps.verses)
        } catch {
            if error.isCancelled {
                return
            }
            crasher.recordError(error, reason: "Failed to retrieve verse text for share")
            listener?.showError(error)
        }
    }

    // MARK: Private

    private static let readingBookmarkNewBadgeMaxViews = 5

    private let audioPreferences = AudioPreferences.shared

    private let deps: Deps
    private let ayahMenuPreferences = AyahMenuPreferences.shared
    /// Nil while they load.
    private var readingBookmarks: ReadingBookmarks?
    /// True while a highlight write runs; color and remove taps are ignored meanwhile, so writes never interleave.
    private var isUpdatingHighlight = false

    // MARK: - Helper

    /// Dismisses the menu, then runs `write`; a failure is shown once the menu is gone.
    private func updateHighlight(failureReason: String, write: () async throws -> Void) async {
        isUpdatingHighlight = true
        defer { isUpdatingHighlight = false }
        listener?.dismissAyahMenu()
        do {
            try await write()
        } catch {
            if error.isCancelled {
                return
            }
            crasher.recordError(error, reason: failureReason)
            listener?.showError(error)
        }
    }

    private func makeSuggestedReadingBookmark() -> ReadingBookmark? {
        guard let ayah = selectedAyah, let readingBookmarks else {
            return nil
        }
        return deps.readingBookmarkActions.suggested(in: readingBookmarks, at: .ayah(ayah))
    }

    private func makeReadingBookmarkState() -> AyahMenuUI.ReadingBookmarkState {
        let showsNewBadge = recordReadingBookmarkNewBadgeView()
        guard let ayah = selectedAyah else {
            return .disabled(message: l("ayah.menu.reading-bookmark.single-ayah-only"))
        }
        guard let bookmark = suggestedReadingBookmark else {
            return .loading
        }
        return .available(.init(bookmark, target: .ayah(ayah), showsNewBadge: showsNewBadge))
    }

    private func recordReadingBookmarkNewBadgeView() -> Bool {
        // Unknown until the bookmarks load: neither show, count, nor retire.
        guard let readingBookmarks else {
            return false
        }
        // Retire for good once a bookmark exists, so removing every bookmark later doesn't bring it back.
        if !readingBookmarks.placed.isEmpty {
            ayahMenuPreferences.isReadingBookmarkNewBadgeRetired = true
        }
        guard selectedAyah != nil,
              !ayahMenuPreferences.isReadingBookmarkNewBadgeRetired,
              ayahMenuPreferences.readingBookmarkNewBadgeViews < Self.readingBookmarkNewBadgeMaxViews
        else {
            return false
        }
        ayahMenuPreferences.readingBookmarkNewBadgeViews += 1
        return true
    }

    private func retrieveSelectedAyahText() async throws -> [String] {
        try await deps.textRetriever.textForVerses(deps.verses)
    }
}
