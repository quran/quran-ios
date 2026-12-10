//
//  MoreMenuViewModelTwoPagesTests.swift
//
//
//  Created by Mohamed Afifi on 2026-12-09.
//

import QuranTextKit
import XCTest
@testable import MoreMenuFeature

@MainActor
final class MoreMenuViewModelTwoPagesTests: XCTestCase {
    // MARK: Internal

    override func setUp() {
        super.setUp()
        savedValue = UserDefaults.standard.object(forKey: key)
        UserDefaults.standard.removeObject(forKey: key)
    }

    override func tearDown() {
        UserDefaults.standard.set(savedValue, forKey: key)
        super.tearDown()
    }

    func test_notChosen_compactHeight_showsOffAndStoresNothing() {
        let viewModel = makeViewModel(isRegularHeight: false)

        XCTAssertFalse(viewModel.twoPagesEnabled)
        XCTAssertNil(QuranContentStatePreferences.shared.twoPagesEnabled)
    }

    func test_notChosen_regularHeight_showsOn() {
        let viewModel = makeViewModel(isRegularHeight: true)

        XCTAssertTrue(viewModel.twoPagesEnabled)
    }

    func test_turningOn_storesTheChoice() {
        let viewModel = makeViewModel(isRegularHeight: false)

        viewModel.twoPagesEnabled = true

        XCTAssertEqual(QuranContentStatePreferences.shared.twoPagesEnabled, true)
    }

    // MARK: Private

    // Private to QuranTextKit, so repeated here.
    private let key = "twoPagesEnabled"
    private var savedValue: Any?

    private func makeViewModel(isRegularHeight: Bool) -> MoreMenuViewModel {
        MoreMenuViewModel(model: MoreMenuModel(isWordPointerActive: false, state: MoreMenuControlsState(), isRegularHeight: isRegularHeight))
    }
}
