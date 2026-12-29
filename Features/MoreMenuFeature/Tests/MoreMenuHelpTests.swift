//
//  MoreMenuHelpTests.swift
//

import AccessibilityTestSupport
import HelpFeature
import Localization
import SwiftUI
import XCTest
@testable import MoreMenuFeature

/// The Help row at the end of the ••• menu, and the line about text size in Themes & Settings.
@MainActor
final class MoreMenuHelpTests: XCTestCase {
    // MARK: Internal

    func test_helpRow_opensThePageAboutTheButtonsOnAPage() {
        var opened: [HelpTopic] = []
        let sut = makeViewModel(openHelp: { opened.append($0) })

        XCTAssertTrue(sut.canOpenHelp)
        sut.openPageHelp()

        XCTAssertEqual(opened, [.buttonsOnAPage])
    }

    func test_textSizeLine_opensThePageAboutTextSize() {
        var opened: [HelpTopic] = []
        let sut = makeViewModel(openHelp: { opened.append($0) })

        sut.openTextSizeHelp()

        XCTAssertEqual(opened, [.textSize])
    }

    func test_helpRow_isOneButtonNamedHelp_thatOpensHelp() throws {
        var taps = 0
        let hosted = HostedAccessibilityElements(MoreMenuHelp { taps += 1 })
        defer { hosted.close() }

        let row = try XCTUnwrap(hosted.elements.first)
        XCTAssertEqual(hosted.elements.count, 1)
        XCTAssertEqual(row.accessibilityLabel, l("help.title"))
        XCTAssertTrue(row.accessibilityTraits.contains(.button))

        XCTAssertTrue(row.accessibilityActivate())
        XCTAssertEqual(taps, 1)
    }

    func test_textSizeLine_namesTheOtherReadingView_andItsLinkOpensHelp() throws {
        var taps = 0
        let hosted = HostedAccessibilityElements(ThemeSettingsTextSizeHint { taps += 1 })
        defer { hosted.close() }

        let line = try XCTUnwrap(hosted.elements.first)
        let label = try XCTUnwrap(line.accessibilityLabel)
        XCTAssertTrue(label.contains(l("menu.translation")), label)
        XCTAssertTrue(label.hasSuffix(l("link.learn-more")), label)

        XCTAssertTrue(line.accessibilityActivate())
        XCTAssertEqual(taps, 1)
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
