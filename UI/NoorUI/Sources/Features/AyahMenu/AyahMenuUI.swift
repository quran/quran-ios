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

        public init(
            play: @escaping AsyncAction,
            repeatVerses: @escaping AsyncAction,
            highlight: @Sendable @escaping (HighlightColor) async -> Void,
            removeHighlight: @escaping AsyncAction,
            bookmark: @escaping AsyncAction,
            addNote: @escaping AsyncAction,
            showTranslation: @escaping AsyncAction,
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
            self.showTranslation = showTranslation
            self.share = share
            self.toggleReadingBookmark = toggleReadingBookmark
            self.showReadingBookmarkMenu = showReadingBookmarkMenu
        }

        // MARK: Internal

        let play: AsyncAction
        let repeatVerses: AsyncAction
        let highlight: @Sendable (HighlightColor) async -> Void
        let removeHighlight: AsyncAction
        let bookmark: AsyncAction
        let addNote: AsyncAction
        let showTranslation: AsyncAction
        let share: AsyncAction
        /// Sets, moves, or removes the likely reading at the ayah.
        let toggleReadingBookmark: AsyncAction
        let showReadingBookmarkMenu: AsyncAction
    }

    public struct DataObject {
        // MARK: Lifecycle

        public init(
            title: MultipartText,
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
            self.title = title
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

        // MARK: Internal

        /// The selected ayahs, like "Al-Baqarah 2:17–18".
        let title: MultipartText
        let state: NoteState
        let actions: Actions
        let notesTitle: String
        /// Whether any selected ayah is in Favorites or another collection.
        let isInCollection: Bool
        /// The color every selected ayah is highlighted in, or `nil` when their colors differ or some aren't highlighted.
        let selectedHighlightColor: HighlightColor?
        /// Whether any selected ayah is highlighted.
        let isHighlighted: Bool
        let readingBookmarkState: ReadingBookmarkState
        let playSubtitle: String
        let repeatSubtitle: String
        let isTranslationView: Bool
    }

    // MARK: Public

    public enum NoteState {
        case noHighlight
        case noted
    }

    public enum ReadingBookmarkState: Equatable {
        case disabled(message: String)
        /// The bookmarks are still loading, so the row can't tell what its action would do yet.
        case loading
        case available(ReadingBookmarkRow)
    }

    /// The reading bookmark button's action on the likely reading, like "Move here".
    public struct ReadingBookmarkRow: Equatable, ReadingBookmarkDisplayable {
        // MARK: Lifecycle

        /// - Parameter title: The action alone, like "Move here", since the icon's color and the subtitle say which
        ///   reading.
        public init(slot: ReadingBookmarkSlot, title: String, name: String?, location: Location, showsNewBadge: Bool) {
            self.slot = slot
            self.title = title
            self.name = name
            self.location = location
            self.showsNewBadge = showsNewBadge
        }

        // MARK: Public

        public enum Location: Equatable {
            /// At this ayah, so the button removes it.
            case here
            case elsewhere(PlacedReadingBookmark.Placement)
            case unplaced
        }

        public let slot: ReadingBookmarkSlot
        public let title: String
        public let name: String?
        public let location: Location
        public let showsNewBadge: Bool
    }
}
