//
//  MoreMenuModel.swift
//
//
//  Created by Afifi, Mohamed on 8/29/21.
//

public struct MoreMenuModel {
    // MARK: Lifecycle

    public init(isWordPointerActive: Bool, state: MoreMenuControlsState, isRegularHeight: Bool) {
        self.isWordPointerActive = isWordPointerActive
        self.state = state
        self.isRegularHeight = isRegularHeight
    }

    #if QURAN_SYNC
    /// - Parameter showsReadingBookmarks: Whether the menu starts with the reading bookmarks row.
    public init(
        isWordPointerActive: Bool,
        state: MoreMenuControlsState,
        isRegularHeight: Bool,
        showsReadingBookmarks: Bool
    ) {
        self.init(isWordPointerActive: isWordPointerActive, state: state, isRegularHeight: isRegularHeight)
        self.showsReadingBookmarks = showsReadingBookmarks
    }
    #endif

    // MARK: Public

    public var isWordPointerActive: Bool
    public var state: MoreMenuControlsState

    // MARK: Internal

    /// Decides two pages until the person chooses.
    let isRegularHeight: Bool
    #if QURAN_SYNC
    private(set) var showsReadingBookmarks = false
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
