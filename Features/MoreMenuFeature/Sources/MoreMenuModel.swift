//
//  MoreMenuModel.swift
//
//
//  Created by Afifi, Mohamed on 8/29/21.
//

import HelpFeature

public struct MoreMenuModel {
    // MARK: Lifecycle

    /// - Parameter openHelp: Opens a help page once the menu, or the sheet it opened, has closed. With it, the
    ///   menu ends with a Help row, and Themes & Settings says where text size is when its size rows are hidden.
    public init(
        isWordPointerActive: Bool,
        state: MoreMenuControlsState,
        isRegularHeight: Bool,
        openHelp: ((HelpTopic) -> Void)? = nil
    ) {
        self.isWordPointerActive = isWordPointerActive
        self.state = state
        self.isRegularHeight = isRegularHeight
        self.openHelp = openHelp
    }

    // MARK: Public

    public var isWordPointerActive: Bool
    public var state: MoreMenuControlsState

    // MARK: Internal

    /// Decides two pages until the person chooses.
    let isRegularHeight: Bool
    let openHelp: ((HelpTopic) -> Void)?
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
    public var ayahIndicators = ConfigState.alwaysOff
    public var orientation = ConfigState.conditional
    public var fontSize = ConfigState.conditional
    public var twoPages = ConfigState.conditional
    public var verticalScrolling = ConfigState.conditional
    public var theme = ConfigState.conditional
}
