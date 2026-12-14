//
//  AyahMenuUI.swift
//
//
//  Created by Afifi, Mohamed on 7/25/21.
//

import QuranAnnotations
import UIx

public enum AyahMenuUI {
    public struct Actions {
        // MARK: Lifecycle

        #if QURAN_SYNC
        public init(
            play: @escaping AsyncAction,
            repeatVerses: @escaping AsyncAction,
            highlight: @Sendable @escaping (HighlightColor) async -> Void,
            removeHighlight: @escaping AsyncAction,
            bookmark: @escaping AsyncAction,
            addNote: @escaping AsyncAction,
            deleteNote: @escaping AsyncAction,
            showTranslation: @escaping AsyncAction,
            copy: @escaping AsyncAction,
            share: @escaping AsyncAction,
            toggleReadingBookmark: @escaping AsyncAction,
            showReadingBookmarkMenu: @escaping AsyncAction
        ) {
            self.play = play
            self.repeatVerses = repeatVerses
            self.highlight = highlight
            self.removeHighlight = removeHighlight
            self.bookmark = bookmark
            self.addNote = addNote
            self.deleteNote = deleteNote
            self.showTranslation = showTranslation
            self.copy = copy
            self.share = share
            self.toggleReadingBookmark = toggleReadingBookmark
            self.showReadingBookmarkMenu = showReadingBookmarkMenu
        }
        #else
        public init(
            play: @escaping AsyncAction,
            repeatVerses: @escaping AsyncAction,
            highlight: @Sendable @escaping (HighlightColor) async -> Void,
            addNote: @escaping AsyncAction,
            deleteNote: @escaping AsyncAction,
            showTranslation: @escaping AsyncAction,
            copy: @escaping AsyncAction,
            share: @escaping AsyncAction
        ) {
            self.play = play
            self.repeatVerses = repeatVerses
            self.highlight = highlight
            self.addNote = addNote
            self.deleteNote = deleteNote
            self.showTranslation = showTranslation
            self.copy = copy
            self.share = share
        }
        #endif

        // MARK: Internal

        let play: AsyncAction
        let repeatVerses: AsyncAction
        let highlight: @Sendable (HighlightColor) async -> Void
        #if QURAN_SYNC
        let removeHighlight: AsyncAction
        let bookmark: AsyncAction
        #endif
        let addNote: AsyncAction
        let deleteNote: AsyncAction
        let showTranslation: AsyncAction
        let copy: AsyncAction
        let share: AsyncAction
        #if QURAN_SYNC
        /// Sets, moves, or removes the likely reading at the ayah.
        let toggleReadingBookmark: AsyncAction
        /// Opens the list of every reading bookmark.
        let showReadingBookmarkMenu: AsyncAction
        #endif
    }

    public struct DataObject {
        // MARK: Lifecycle

        #if QURAN_SYNC
        public init(
            state: NoteState,
            notesTitle: String,
            isInCollection: Bool,
            selectedHighlightColor: HighlightColor?,
            isHighlighted: Bool,
            playSubtitle: String,
            repeatSubtitle: String,
            actions: Actions,
            isTranslationView: Bool,
            readingBookmarkState: ReadingBookmarkState
        ) {
            self.state = state
            self.notesTitle = notesTitle
            self.isInCollection = isInCollection
            self.selectedHighlightColor = selectedHighlightColor
            self.isHighlighted = isHighlighted
            self.playSubtitle = playSubtitle
            self.repeatSubtitle = repeatSubtitle
            self.actions = actions
            self.isTranslationView = isTranslationView
            self.readingBookmarkState = readingBookmarkState
        }
        #else
        public init(
            highlightingColor: HighlightColor,
            state: NoteState,
            playSubtitle: String,
            repeatSubtitle: String,
            actions: Actions,
            isTranslationView: Bool
        ) {
            self.highlightingColor = highlightingColor
            self.state = state
            self.playSubtitle = playSubtitle
            self.repeatSubtitle = repeatSubtitle
            self.actions = actions
            self.isTranslationView = isTranslationView
        }
        #endif

        // MARK: Internal

        let state: NoteState
        let actions: Actions
        #if QURAN_SYNC
        let notesTitle: String
        /// Whether any selected ayah is in Favorites or another collection.
        let isInCollection: Bool
        /// The color every selected ayah is highlighted in, or `nil` when their colors differ or some aren't highlighted.
        let selectedHighlightColor: HighlightColor?
        /// Whether any selected ayah is highlighted.
        let isHighlighted: Bool
        let readingBookmarkState: ReadingBookmarkState
        #else
        let highlightingColor: HighlightColor
        #endif
        let playSubtitle: String
        let repeatSubtitle: String
        let isTranslationView: Bool
    }

    // MARK: Public

    public enum NoteState {
        case noHighlight
        case highlighted
        case noted
    }

    #if QURAN_SYNC
    public enum ReadingBookmarkState: Equatable {
        case disabled(message: String)
        /// The bookmarks are still loading, so the row can't tell what its action would do yet.
        case loading
        case available(ReadingBookmarkRow)
    }

    /// The reading bookmark row's action on the likely reading, like "Move Teal Here".
    public struct ReadingBookmarkRow: Equatable {
        // MARK: Lifecycle

        /// - Parameter displayName: The likely reading's name, or its color when it has none, for VoiceOver.
        public init(slot: ReadingBookmarkSlot, title: String, displayName: String, location: Location, showsNewBadge: Bool) {
            self.slot = slot
            self.title = title
            self.displayName = displayName
            self.location = location
            self.showsNewBadge = showsNewBadge
        }

        // MARK: Public

        /// Where the likely reading is now.
        public enum Location: Equatable {
            /// At this ayah, so the row removes it.
            case here
            case elsewhere(PlacedReadingBookmark.Placement)
            case unplaced
        }

        public let slot: ReadingBookmarkSlot
        public let title: String
        public let displayName: String
        public let location: Location
        public let showsNewBadge: Bool
    }
    #endif
}
