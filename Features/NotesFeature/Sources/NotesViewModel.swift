//
//  NotesViewModel.swift
//
//
//  Created by Mohamed Afifi on 2023-07-16.
//

import AnnotationsService
import AuthenticationClient
import Combine
import Crashing
import Foundation
import HelpFeature
import LegacyDataMigration
import Localization
import MobileCore
import NoorUI
import QuranAnnotations
import QuranKit
import QuranLocalization
import QuranTextKit
import ReadingService
import SwiftUI
import UIx
import Utilities
import VLogging

@MainActor
final class NotesViewModel: ObservableObject {
    // MARK: Lifecycle

    init(
        authenticationClient: any AuthenticationClient,
        quranDataService: MobileSyncDataService,
        noteService: MobileSyncNoteService,
        ayahHighlightService: MobileSyncAyahHighlightService,
        textService: QuranTextDataService,
        textRetriever: ShareableVerseTextRetriever,
        navigateTo: @escaping (AyahNumber) -> Void,
        editNote: @escaping (Note) -> Void,
        showHighlights: @escaping () -> Void,
        openHelp: @escaping (HelpTopic) -> Void
    ) {
        self.authenticationClient = authenticationClient
        self.quranDataService = quranDataService
        self.noteService = noteService
        self.ayahHighlightService = ayahHighlightService
        showHighlightsAction = showHighlights
        self.openHelp = openHelp
        hadLegacyHighlights = legacyImportPreferences.hadHighlights
        isHighlightsTipDismissed = notesPreferences.isHighlightsTipDismissed
        self.textService = textService
        self.textRetriever = textRetriever
        reading = ReadingPreferences.shared.reading
        self.navigateTo = navigateTo
        editNoteAction = editNote
        readingPreferences.$reading
            .assign(to: &$reading)
        // Follow sign-in and sign-out elsewhere, such as in Settings.
        authenticationClient.authenticationStateChanges
            .map { $0 == .authenticated }
            .receive(on: DispatchQueue.main)
            .assign(to: &$isAuthenticated)
        // A late CloudKit arrival can bring 3.0 highlights after Notes appears.
        legacyImportPreferences.$hadHighlights
            .receive(on: DispatchQueue.main)
            .assign(to: &$hadLegacyHighlights)
    }

    // MARK: Internal

    @Published var editMode: EditMode = .inactive
    @Published var error: Error? = nil
    /// The note to ask about before deleting it, since Undo can't bring it back.
    @Published var notePendingDeletion: Note?
    @Published var isAuthenticated = false
    @Published private(set) var highlights: [AyahNumber: HighlightColor] = [:]
    @Published private(set) var hadLegacyHighlights: Bool
    @Published private(set) var isHighlightsTipDismissed: Bool
    @Published var notes: [NoteItem] = []
    @Published var searchTerm: String = ""
    @Published var reading: Reading

    /// Pull-to-refresh, when signed in. Not tied to edit mode: toggling it rebuilds the list.
    var canRefresh: Bool {
        isAuthenticated
    }

    /// The "Highlights now live in Bookmarks" card, for upgraders whose 3.0 notes held highlights
    /// that they still have.
    var showsHighlightsTip: Bool {
        hadLegacyHighlights && !highlights.isEmpty && !isHighlightsTipDismissed
    }

    /// The line under the list that says where highlights are, with a link to what changed. It takes over from
    /// the card once the card is retired, so an upgrader who comes back for their colored ayahs still finds a
    /// trace of them. While the card shows, it already says so. Like the card, it leaves search results alone.
    var showsHighlightsMovedLine: Bool {
        hadLegacyHighlights && !highlights.isEmpty && isHighlightsTipDismissed && !isSearching
    }

    /// Whether the list shows search results.
    var isSearching: Bool {
        !searchTerm.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// Where the user's highlights went, for the empty state.
    var highlightsSummary: NotesHighlightsSummary? {
        guard !highlights.isEmpty else {
            return nil
        }
        let colors = Set(highlights.values)
        return NotesHighlightsSummary(
            colors: Array(HighlightColor.sortedByUsage(in: highlights.values).filter(colors.contains).prefix(4)),
            wereListedInNotes: hadLegacyHighlights
        )
    }

    var filteredNotes: [NoteItem] {
        let term = searchTerm.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !term.isEmpty else {
            return notes
        }
        return notes.filter { item in
            if item.noteText.range(of: term, options: .caseInsensitive) != nil {
                return true
            }
            let suras = Set(item.note.verses.map(\.sura))
            return suras.contains { $0.localizedName().range(of: term, options: .caseInsensitive) != nil }
        }
    }

    func start() async {
        isAuthenticated = await authenticationClient.safelyRestoreState() == .authenticated
        logger.info("Quran Sync: restored authentication from Notes. Authenticated: \(isAuthenticated)")
        async let observingNotes: Void = observeNotes()
        async let observingHighlights: Void = observeHighlights()
        _ = await (observingNotes, observingHighlights)
    }

    /// Waits for a sync; failures are only logged, as Settings › Sync shows them.
    /// - Returns: `nil` when signed out or it stopped waiting.
    @discardableResult
    func refresh() async -> MobileSyncNowResult? {
        guard isAuthenticated else {
            return nil
        }
        logger.info("Quran Sync: userRequestedRefresh from Notes")
        do {
            let result = try await quranDataService.syncNow()
            logger.info("Quran Sync: refresh from Notes finished. \(result)")
            return result
        } catch is CancellationError {
            logger.info("Quran Sync: stopped waiting for the refresh from Notes; the sync goes on")
        } catch {
            logger.error("Quran Sync: refresh from Notes failed: \(error)")
        }
        return nil
    }

    /// Opens the Bookmarks tab, which lists highlights by color, and retires the card.
    func showHighlights() {
        logger.info("Notes: show highlights in Bookmarks")
        dismissHighlightsTip()
        showHighlightsAction()
    }

    func dismissHighlightsTip() {
        notesPreferences.isHighlightsTipDismissed = true
        isHighlightsTipDismissed = true
    }

    /// Opens the help page about what changed in the Notes tab in 3.1 and where highlights are now, from the
    /// card, the line under the list or the empty state. The card stays: it goes once its highlights have
    /// been shown.
    func openWhatChanged() {
        logger.info("Notes: open what changed")
        openHelp(.notesIn3_1)
    }

    func navigateTo(_ item: NoteItem) {
        logger.info("Notes: select note at \(item.note.startAyah.nonLocalizedDescription)")
        navigateTo(item.note.startAyah)
    }

    func editNote(_ item: NoteItem) {
        logger.info("Notes: edit note at \(item.note.startAyah.nonLocalizedDescription)")
        editNoteAction(item.note)
    }

    /// - Returns: `nil` when the note isn't deleted now, such as one to ask about first.
    func deleteItem(_ item: NoteItem) -> NoteDeletion? {
        let note = item.note
        guard noteService.canRestoreNote(note) else {
            logger.info("Notes: confirm deleting a note that can't be restored")
            notePendingDeletion = note
            return nil
        }
        guard let remove = removeNote(note) else {
            return nil
        }
        return {
            guard await remove() else {
                return nil
            }
            // The toast can outlive this screen, so Undo keeps the view model alive until it restores.
            return NoteUndoToast.deleted(note) {
                Task { @MainActor in
                    await self.restoreDeletedNote(note)
                }
            }
        }
    }

    /// Deletes a note the user confirmed, with no Undo.
    func deleteConfirmedNote(_ note: Note) async {
        _ = await removeNote(note)?()
    }

    func prepareNotesForSharing() async throws -> String {
        let errorReason = "Failed to share synced notes"
        return try await crasher.recordError(errorReason) {
            var notesText = [String]()
            let notes: [NoteItem] = await self.notes
            for (index, note) in notes.enumerated() {
                let title = [note.noteText.trimmingCharacters(in: .newlines), ""]
                let verses = try await textRetriever.textForVerses(note.note.verses)

                notesText.append(contentsOf: title + verses)
                if index != notes.count - 1 {
                    notesText.append(contentsOf: ["", "", ""])
                }
            }
            return notesText.joined(separator: "\n")
        }
    }

    // MARK: Private

    private let authenticationClient: any AuthenticationClient
    private let quranDataService: MobileSyncDataService
    private let noteService: MobileSyncNoteService
    private let ayahHighlightService: MobileSyncAyahHighlightService
    private let showHighlightsAction: () -> Void
    private let openHelp: (HelpTopic) -> Void
    private let legacyImportPreferences = LegacyImportPreferences.shared
    private let notesPreferences = NotesPreferences.shared
    private let textService: QuranTextDataService
    private let textRetriever: ShareableVerseTextRetriever
    private let navigateTo: (AyahNumber) -> Void
    private let editNoteAction: (Note) -> Void
    private let readingPreferences = ReadingPreferences.shared
    private var pendingDeletionIDs: Set<NoteItem.ID> = []

    /// Hides the note, then returns the operation that deletes it and says whether it did.
    private func removeNote(_ note: Note) -> (@MainActor @Sendable () async -> Bool)? {
        guard pendingDeletionIDs.insert(note.id).inserted else {
            return nil
        }
        guard let index = notes.firstIndex(where: { $0.id == note.id }) else {
            pendingDeletionIDs.remove(note.id)
            return nil
        }

        let item = notes.remove(at: index)

        return { [weak self] in
            guard let self else { return false }
            defer { pendingDeletionIDs.remove(note.id) }
            logger.info("Quran Sync: deleting note spanning \(note.verses.count) ayah(s)")
            do {
                try await noteService.removeNote(note)
                return true
            } catch {
                logger.error("Quran Sync: failed to delete note: \(error)")
                restore(item, at: index)
                self.error = error
                return false
            }
        }
    }

    private func restoreDeletedNote(_ note: Note) async {
        logger.info("Quran Sync: undo deleting a note")
        do {
            try await noteService.restoreNote(note)
        } catch {
            logger.error("Quran Sync: failed to restore a deleted note: \(error)")
            self.error = error
        }
    }

    private func observeNotes() async {
        let notesSequence = readingPreferences.readings().flatMapLatest { [noteService] reading in
            noteService.notesSequence(quran: reading.quran)
        }
        do {
            for try await notes in notesSequence {
                self.notes = await noteItems(with: notes)
                    .filter { !pendingDeletionIDs.contains($0.id) }
            }
        } catch {
            guard !Task.isCancelled else { return }
            logger.error("Quran Sync: failed to observe notes: \(error)")
            self.error = error
        }
    }

    private func observeHighlights() async {
        let highlightsSequence = readingPreferences.readings().flatMapLatest { [ayahHighlightService] reading in
            ayahHighlightService.highlightsSequence(quran: reading.quran)
        }
        do {
            for try await highlights in highlightsSequence {
                self.highlights = highlights
            }
        } catch {
            guard !Task.isCancelled else { return }
            logger.error("Quran Sync: failed to observe highlights in Notes: \(error)")
        }
    }

    private func restore(_ item: NoteItem, at index: Int) {
        notes.removeAll { $0.id == item.id }
        notes.insert(item, at: min(index, notes.endIndex))
    }

    private nonisolated func noteItems(with notes: [Note]) async -> [NoteItem] {
        await withTaskGroup(of: (Int, NoteItem).self) { group in
            for (index, note) in notes.enumerated() {
                group.addTask {
                    (index, await self.noteItem(with: note))
                }
            }

            return await group.collect()
                .sorted { $0.0 < $1.0 }
                .map(\.1)
        }
    }

    private nonisolated func noteItem(with note: Note) async -> NoteItem {
        do {
            let verseText = try await textService.numberedArabicText(for: note.verses)
            return NoteItem(note: note, quranText: verseText)
        } catch {
            crasher.recordError(error, reason: "NotesViewModel.textForVerses")
            return NoteItem(note: note, quranText: nil)
        }
    }
}

/// The user's highlights, for the Notes empty state.
struct NotesHighlightsSummary: Equatable {
    /// Up to four of the colors the user highlighted with, the most used first, as Bookmarks orders them.
    let colors: [HighlightColor]
    /// Whether an import brought highlights from 3.0, which listed them here. Then "No notes yet" can read as
    /// "my notes are gone", so the empty state also links to what changed.
    let wereListedInNotes: Bool
}
