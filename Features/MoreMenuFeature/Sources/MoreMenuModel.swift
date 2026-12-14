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
    /// - Parameter readingBookmarkPlacedSlots: The reading bookmarks placed anywhere, whose ribbons fill in the
    ///   first row, which opens the list of every reading bookmark; nil for no such row.
    public init(
        isWordPointerActive: Bool,
        state: MoreMenuControlsState,
        isRegularHeight: Bool,
        readingBookmarkPlacedSlots: Set<ReadingBookmarkSlot>?
    ) {
        self.init(isWordPointerActive: isWordPointerActive, state: state, isRegularHeight: isRegularHeight)
        self.readingBookmarkPlacedSlots = readingBookmarkPlacedSlots
    }
    #endif

    // MARK: Public

    public var isWordPointerActive: Bool
    public var state: MoreMenuControlsState

    // MARK: Internal

    /// Decides two pages until the person chooses.
    let isRegularHeight: Bool
    #if QURAN_SYNC
    /// The reading bookmarks placed anywhere, or nil when the menu has no reading bookmarks row.
    private(set) var readingBookmarkPlacedSlots: Set<ReadingBookmarkSlot>?
    #endif
}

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
