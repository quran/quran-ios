//
//  AppWhatsNewHelpTests.swift
//

import AppMigrator
import HelpFeature
import Localization
import UIKit
import XCTest
@testable import WhatsNewFeature

/// The What's new card about bookmarks, and the help page its Learn More button opens.
@MainActor
final class AppWhatsNewHelpTests: XCTestCase {
    // MARK: Internal

    override func setUp() async throws {
        try await super.setUp()
        AppWhatsNewVersionStore.reset()
    }

    override func tearDown() async throws {
        AppWhatsNewVersionStore.reset()
        try await super.tearDown()
    }

    func test_bundledCards_onlyNameHelpPagesThatExist() async {
        let whatsNew = await AppWhatsNewController.bundledWhatsNew()

        for item in whatsNew.versions.flatMap(\.items) where item.help != nil {
            XCTAssertNotNil(item.helpTopic, "\(item.title) names the help page \(item.help ?? ""), which doesn't exist")
        }
    }

    func test_bookmarksCard_saysThreeThings_andLeadsToWhatChanged() async throws {
        let card = try await bookmarksCard()

        XCTAssertNotEqual(card.localizedTitle, card.title, "The title has a string")
        XCTAssertEqual(card.localizedDetails.count, 3)
        XCTAssertEqual(card.helpTopic, .bookmarksIn3_1)
    }

    func test_aCardWithoutAHelpPage_hasNoLearnMore() {
        let card = WhatsNewItem(title: "new.reading_layouts", subtitle: "new.reading_layouts.details", image: "book", tags: nil)

        XCTAssertNil(card.helpTopic)
    }

    func test_updatingFrom3_0_showsTheBookmarksCardAfterNotNow() async throws {
        store.lastSeenVersion = "3.0.1"
        let presenter = PresenterFake()
        let sut = WhatsNewControllerFactory.make(launchVersion: .update(from: "3.0.2", to: "3.1"))
        let versions = await sut.versionsToPresent(in: AppWhatsNewController.bundledWhatsNew())
        sut.present(versions, from: presenter, onChooseAnotherIcon: nil)

        try XCTUnwrap(presenter.presentedController as? SyncRevealViewController).rootView.onNotNow()

        XCTAssertEqual(try featureList(presentedBy: presenter).rootView.items.map(\.title), ["new.bookmarks_changed"])
    }

    func test_learnMore_opensTheHelpPageOverTheList() throws {
        var opened: [(topic: HelpTopic, presenter: UIViewController)] = []
        let presenter = PresenterFake()
        let sut = WhatsNewControllerFactory.make(
            launchVersion: .update(from: "3.0.2", to: "3.1"),
            openHelp: { opened.append(($0, $1)) }
        )
        sut.present([WhatsNewVersion(version: "3.1", items: [bookmarksItem], reveal: nil)], from: presenter, onChooseAnotherIcon: nil)
        let features = try featureList(presentedBy: presenter)

        features.rootView.openHelp(.bookmarksIn3_1)

        XCTAssertEqual(opened.map(\.topic), [.bookmarksIn3_1])
        XCTAssertTrue(opened.first?.presenter === features.navigationController)
        XCTAssertNotNil(presenter.presentedController, "What's new stays under the help page")
    }

    /// The card is in the 3.1 entry, so it waits for an entry of a later version to reach these people.
    func test_someoneWhoAlreadySaw3_1_isNotShownTheCard() async {
        store.lastSeenVersion = "3.1"
        let sut = WhatsNewControllerFactory.make(launchVersion: .update(from: "3.1", to: "3.1.3"))

        let versions = await sut.versionsToPresent(in: AppWhatsNewController.bundledWhatsNew())

        XCTAssertEqual(versions.map(\.version), [])
    }

    // MARK: Private

    private let store = AppWhatsNewVersionStore()

    private let bookmarksItem = WhatsNewItem(
        title: "new.bookmarks_changed",
        subtitle: "new.bookmarks_changed.details",
        image: "bookmark",
        tags: nil,
        help: HelpTopic.bookmarksIn3_1.rawValue
    )

    private func bookmarksCard() async throws -> WhatsNewItem {
        let whatsNew = await AppWhatsNewController.bundledWhatsNew()
        return try XCTUnwrap(whatsNew.versions.flatMap(\.items).first { $0.title == "new.bookmarks_changed" })
    }

    private func featureList(presentedBy presenter: PresenterFake) throws -> AppWhatsNewViewController {
        let navigationController = try XCTUnwrap(presenter.presentedController as? UINavigationController)
        return try XCTUnwrap(navigationController.viewControllers.first as? AppWhatsNewViewController)
    }
}
