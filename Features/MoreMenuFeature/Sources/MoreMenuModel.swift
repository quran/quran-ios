//
//  MoreMenuModel.swift
//
//
//  Created by Afifi, Mohamed on 8/29/21.
//

#if QURAN_SYNC
import QuranAnnotations
#endif

public struct MoreMenuModel {
    // MARK: Lifecycle

    public init(isWordPointerActive: Bool, state: MoreMenuControlsState, isRegularHeight: Bool) {
        self.isWordPointerActive = isWordPointerActive
        self.state = state
        self.isRegularHeight = isRegularHeight
    }

    #if QURAN_SYNC
    /// - Parameter readingBookmarks: The first row, which opens the list of every reading bookmark, or nil for none.
    public init(
        isWordPointerActive: Bool,
        state: MoreMenuControlsState,
        isRegularHeight: Bool,
        readingBookmarks: MoreMenuReadingBookmarksItem?
    ) {
        self.init(isWordPointerActive: isWordPointerActive, state: state, isRegularHeight: isRegularHeight)
        self.readingBookmarks = readingBookmarks
    }
    #endif

    // MARK: Public

    public var isWordPointerActive: Bool
    public var state: MoreMenuControlsState

    // MARK: Internal

    /// Decides two pages until the person chooses.
    let isRegularHeight: Bool
    #if QURAN_SYNC
    private(set) var readingBookmarks: MoreMenuReadingBookmarksItem?
    #endif
}

#if QURAN_SYNC
/// The More menu's first row, which opens the list of every reading bookmark in place of the menu.
public struct MoreMenuReadingBookmarksItem {
    // MARK: Lifecycle

    /// - Parameters:
    ///   - placedSlots: The reading bookmarks placed anywhere, whose ribbons fill.
    ///   - open: Opens the list; the menu is still showing.
    public init(placedSlots: Set<ReadingBookmarkSlot>, open: @escaping @MainActor () -> Void) {
        self.placedSlots = placedSlots
        self.open = open
    }

    // MARK: Internal

    let placedSlots: Set<ReadingBookmarkSlot>
    let open: @MainActor () -> Void
}
#endif

public enum ConfigState {
    case alwaysOn
    case alwaysOff
    case conditional
}

public struct MoreMenuControlsState {
    // MARK: Lifecycle

    public init() { }

    // MARK: Public

    public var mode = ConfigState.conditional
    public var translationsSelection = ConfigState.conditional
    public var arabicText = ConfigState.conditional
    public var footnotes = ConfigState.conditional
    public var wordPointer = ConfigState.conditional
    public var linePageDisplay = ConfigState.alwaysOff
    #if QURAN_SYNC
    public var ayahIndicators = ConfigState.alwaysOff
    #endif
    public var orientation = ConfigState.conditional
    public var fontSize = ConfigState.conditional
    public var twoPages = ConfigState.conditional
    public var verticalScrolling = ConfigState.conditional
    public var theme = ConfigState.conditional
}
