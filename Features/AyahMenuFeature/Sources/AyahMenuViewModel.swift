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
#if QURAN_SYNC
import FeaturesSupport
#endif
import Localization
import NoorUI
import QuranAnnotations
import QuranAudioKit
import QuranKit
import QuranLocalization
import QuranTextKit
import ReadingService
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
    #if QURAN_SYNC
    func showNotes(for verses: [AyahNumber], addingNewNote: Bool) async
    #else
    func showNoteEditor(for verses: [AyahNumber]) async
    #endif
    func deleteNotes(in verses: [AyahNumber]) async
    #if QURAN_SYNC
    func showCollectionEditor(for verses: [AyahNumber])
    func showReadingBookmarkMenu(for ayah: AyahNumber, in sourceView: UIView, at point: CGPoint)
    #endif
}

// MARK: - ViewModel

@MainActor
final class AyahMenuViewModel {
    struct Deps {
        let sourceView: UIView
        let pointInView: CGPoint
        let verses: [AyahNumber]
        let textRetriever: ShareableVerseTextRetriever
        let notes: [QuranAnnotations.Note]
        let analytics: AnalyticsLibrary
        #if QURAN_SYNC
        let highlightService: MobileSyncAyahHighlightService
        let highlightVerses: [AyahNumber: HighlightColor]
        let bookmarkedVerses: Set<AyahNumber>
        /// Every reading bookmark slot, or nil while they're still loading.
        let readingBookmarks: [ReadingBookmark]?
        let readingBookmarkActions: ReadingBookmarkActions
        let showToast: (Toast) -> Void
        #else
        let noteService: NoteService
        #endif
        let quranContentStatePreferences = QuranContentStatePreferences.shared
    }

    // MARK: Lifecycle

    init(deps: Deps) {
        self.deps = deps
    }

    // MARK: Internal

    weak var listener: AyahMenuListener?

    var verses: [AyahNumber] { deps.verses }

    var selectedAyah: AyahNumber? {
        deps.verses.count == 1 ? deps.verses.first : nil
    }

    var isTranslationView: Bool {
        deps.quranContentStatePreferences.quranMode == .translation
    }

    #if !QURAN_SYNC
    var highlightingColor: HighlightColor {
        deps.noteService.color(from: deps.notes)
    }
    #endif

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

    #if QURAN_SYNC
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

    /// The reading the row acts on, decided once so the row's title and its action agree.
    private lazy var likelyReadingBookmarkSlot = deps.readingBookmarkActions.likelySlot(among: deps.readingBookmarks ?? [])
    #endif

    var repeatSubtitle: String {
        if deps.verses.count == 1 {
            return l("ayah.menu.selected-verse")
        }
        return l("ayah.menu.selected-verses")
    }

    var noteState: AyahMenuUI.NoteState {
        #if QURAN_SYNC
        return deps.notes.isEmpty ? .noHighlight : .noted
        #else
        if deps.notes.isEmpty {
            return .noHighlight
        } else if containsText(deps.notes) {
            return .noted
        }
        return .highlighted
        #endif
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

    #if QURAN_SYNC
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

    #else
    func updateHighlight(color: HighlightColor) async {
        logger.info("AyahMenu: update verse highlights. Verses: \(deps.verses.map(\.nonLocalizedDescription).joined(separator: ", "))")
        listener?.dismissAyahMenu()

        do {
            _ = try await deps.noteService.updateHighlight(
                verses: deps.verses,
                color: color,
                quran: ReadingPreferences.shared.reading.quran
            )
            logger.info("AyahMenu: notes updated")
        } catch {
            crasher.recordError(error, reason: "Failed to update highlights")
        }
    }
    #endif

    #if QURAN_SYNC
    /// Sets, moves, or removes the likely reading at the selected ayah, then dismisses with the undo toast.
    func toggleReadingBookmark() async {
        guard let ayah = selectedAyah else {
            return
        }
        // Disabled until the bookmarks load, since a bookmark placed elsewhere would be replaced without an undo.
        guard let bookmarks = deps.readingBookmarks else {
            return
        }
        logger.info("AyahMenu: toggle reading bookmark \(likelyReadingBookmarkSlot). Verses: \(ayah.nonLocalizedDescription)")
        listener?.dismissAyahMenu()
        do {
            let change = try await deps.readingBookmarkActions.toggle(
                likelyReadingBookmarkSlot,
                at: .ayah(ayah),
                bookmarks: bookmarks,
                naming: .likely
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
            at: deps.pointInView
        )
    }
    #endif

    func deleteNotes() async {
        logger.info("AyahMenu: delete notes. Verses: \(deps.verses.map(\.nonLocalizedDescription).joined(separator: ", "))")
        listener?.dismissAyahMenu()
        await listener?.deleteNotes(in: deps.verses)
    }

    func editNote() async {
        #if QURAN_SYNC
        logger.info("AyahMenu: show notes. Verses: \(deps.verses.map(\.nonLocalizedDescription).joined(separator: ", "))")
        await listener?.showNotes(for: deps.verses, addingNewNote: deps.notes.isEmpty)
        #else
        logger.info("AyahMenu: edit notes. Verses: \(deps.verses.map(\.nonLocalizedDescription).joined(separator: ", "))")
        await listener?.showNoteEditor(for: deps.verses)
        #endif
    }

    func showTranslation() {
        logger.info("AyahMenu: showTranslation. Verses: \(deps.verses.map(\.nonLocalizedDescription).joined(separator: ", "))")
        listener?.showTranslation(deps.verses)
    }

    func copy() async {
        logger.info("AyahMenu: copy. Verses: \(deps.verses.map(\.nonLocalizedDescription).joined(separator: ", "))")
        // Dismiss only after retrieval succeeds. On failure, `showError` dismisses the menu itself and
        // presents the alert once that dismissal finishes; an earlier dismissal would still be in flight.
        do {
            let lines = try await retrieveSelectedAyahText()
            listener?.dismissAyahMenu()
            UIPasteboard.general.string = lines.joined(separator: "\n")
            deps.analytics.copyVerses(deps.verses)
        } catch {
            if error.isCancelled {
                return
            }
            crasher.recordError(error, reason: "Failed to retrieve verse text for copy")
            listener?.showError(error)
        }
    }

    func share() async {
        logger.info("AyahMenu: share. Verses: \(deps.verses.map(\.nonLocalizedDescription).joined(separator: ", "))")
        do {
            let lines = try await retrieveSelectedAyahText()
            let withNewLines = lines.joined(separator: "\n")
            listener?.shareText([withNewLines], in: deps.sourceView, at: deps.pointInView)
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

    #if QURAN_SYNC
    private static let readingBookmarkNewBadgeMaxViews = 5
    #endif

    private let audioPreferences = AudioPreferences.shared

    private let deps: Deps
    #if QURAN_SYNC
    private let ayahMenuPreferences = AyahMenuPreferences.shared
    /// True while a highlight write runs; color and remove taps are ignored meanwhile, so writes never interleave.
    private var isUpdatingHighlight = false
    #endif

    // MARK: - Helper

    #if QURAN_SYNC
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

    private func makeReadingBookmarkState() -> AyahMenuUI.ReadingBookmarkState {
        let showsNewBadge = recordReadingBookmarkNewBadgeView()
        guard let ayah = selectedAyah else {
            return .disabled(message: l("ayah.menu.reading-bookmark.single-ayah-only"))
        }
        guard let bookmarks = deps.readingBookmarks else {
            return .loading
        }
        let bookmark = bookmarks.readingBookmark(in: likelyReadingBookmarkSlot)
        let location: AyahMenuUI.ReadingBookmarkRow.Location = switch bookmark.placement {
        case .unplaced:
            .unplaced
        case .ayah(let bookmarkedAyah):
            bookmarkedAyah == ayah ? .here : .elsewhere(.ayah(bookmarkedAyah))
        case .page(let page):
            .elsewhere(.page(page))
        }
        let action = ReadingBookmarkTargetAction(bookmark.placement, target: .ayah(ayah))
        return .available(.init(
            slot: likelyReadingBookmarkSlot,
            title: action.title(for: bookmark, naming: .likely),
            displayName: bookmark.displayName,
            location: location,
            showsNewBadge: showsNewBadge
        ))
    }

    private func recordReadingBookmarkNewBadgeView() -> Bool {
        // Unknown until the bookmarks load: neither show, count, nor retire.
        guard let readingBookmarks = deps.readingBookmarks else {
            return false
        }
        // Retire for good once a bookmark exists, so removing every bookmark later doesn't bring it back.
        if readingBookmarks.contains(where: { $0.placement != .unplaced }) {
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
    #endif

    #if !QURAN_SYNC
    private func containsText(_ notes: [QuranAnnotations.Note]) -> Bool {
        notes.contains { note in
            !(note.text ?? "").isEmpty
        }
    }
    #endif

    private func retrieveSelectedAyahText() async throws -> [String] {
        try await deps.textRetriever.textForVerses(deps.verses)
    }
}
