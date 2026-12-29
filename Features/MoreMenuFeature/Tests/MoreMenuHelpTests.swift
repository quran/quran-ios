//
//  MoreMenuHelpTests.swift
//

import HelpFeature
import SwiftUI
import XCTest
@testable import MoreMenuFeature

/// The Help row at the end of the ••• menu, and the line about text size in Themes & Settings.
@MainActor
final class MoreMenuHelpTests: XCTestCase {
    // MARK: Internal

    func test_menuWithAWayToHelp_opensTheTopicItIsAskedFor() {
        var opened: [HelpTopic] = []
        let sut = makeViewModel(openHelp: { opened.append($0) })

        XCTAssertTrue(sut.canOpenHelp)
        sut.openHelp(.buttonsOnAPage)

        XCTAssertEqual(opened, [.buttonsOnAPage])
    }

    func test_menuWithoutAWayToHelp_hasNoHelp() {
        let sut = makeViewModel(openHelp: nil)

        XCTAssertFalse(sut.canOpenHelp)
    }

    func test_themeSettings_sayWhereTextSizeIs_onlyWhenTheSizeRowsAreHidden() {
        let hidden = height(showFontSize: false, openTextSizeHelp: nil)
        let hiddenWithHint = height(showFontSize: false, openTextSizeHelp: {})
        let shown = height(showFontSize: true, openTextSizeHelp: nil)
        let shownWithHelp = height(showFontSize: true, openTextSizeHelp: {})

        XCTAssertGreaterThan(hiddenWithHint, hidden, "The line adds to the sheet in Arabic view")
        XCTAssertEqual(shownWithHelp, shown, "No line where the size rows are")
    }

    // MARK: Private

    private func makeViewModel(openHelp: ((HelpTopic) -> Void)?) -> MoreMenuViewModel {
        MoreMenuViewModel(model: MoreMenuModel(
            isWordPointerActive: false,
            state: MoreMenuControlsState(),
            isRegularHeight: false,
            openHelp: openHelp
        ))
    }

    private func height(showFontSize: Bool, openTextSizeHelp: (() -> Void)?) -> CGFloat {
        MoreMenuThemeSettingsView(
            viewModel: MoreMenuThemeSettingsViewModel(),
            showFontSize: showFontSize,
            showArabicFontSize: true,
            openTextSizeHelp: openTextSizeHelp
        )
        .contentHeight(width: 390, contentSizeCategory: .large)
    }
}
