//
//  AppWhatsNewHelpTests.swift
//

import AnalyticsFake
import AppMigrator
import AuthenticationClientFake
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
        let sut = WhatsNewControllerFactory.make(launchVersion: .update(from: "3.0.2", to: "3.1.4"))
        let versions = await sut.versionsToPresent(in: AppWhatsNewController.bundledWhatsNew())
        sut.present(versions, from: presenter, onChooseAnotherIcon: nil)

        try XCTUnwrap(presenter.presentedController as? SyncRevealViewController).rootView.onNotNow()

        XCTAssertEqual(try featureList(presentedBy: presenter).rootView.items.map(\.title), ["new.bookmarks_changed"])
        XCTAssertEqual(store.lastSeenVersion, "3.1.4")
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

    /// The card has its own entry above the sync reveal's, so it reaches a person who already saw the reveal.
    func test_someoneWhoAlreadySaw3_1_isShownTheCardStraightAway() async throws {
        store.lastSeenVersion = "3.1"
        let presenter = PresenterFake()
        let sut = WhatsNewControllerFactory.make(launchVersion: .update(from: "3.1.3", to: "3.1.4"))

        let versions = await sut.versionsToPresent(in: AppWhatsNewController.bundledWhatsNew())
        sut.present(versions, from: presenter, onChooseAnotherIcon: nil)

        XCTAssertEqual(versions.map(\.version), ["3.1.4"])
        XCTAssertEqual(try featureList(presentedBy: presenter).rootView.items.map(\.title), ["new.bookmarks_changed"])
        XCTAssertEqual(store.lastSeenVersion, "3.1.4")
    }

    func test_someoneSignedInWhoUpdatesFrom3_0_skipsTheSyncReveal_andIsShownTheCard() async throws {
        store.lastSeenVersion = "3.0.1"
        let authenticationClient = AuthenticationClientFake()
        authenticationClient.authenticationStateValue = .authenticated
        let presenter = PresenterFake()
        let sut = WhatsNewControllerFactory.make(
            authenticationClient: authenticationClient,
            launchVersion: .update(from: "3.0.2", to: "3.1.4")
        )

        let versions = await sut.versionsToPresent(in: AppWhatsNewController.bundledWhatsNew())
        sut.present(versions, from: presenter, onChooseAnotherIcon: nil)

        XCTAssertEqual(versions.map(\.version), ["3.1.4"])
        XCTAssertEqual(try featureList(presentedBy: presenter).rootView.items.map(\.title), ["new.bookmarks_changed"])
        XCTAssertEqual(store.lastSeenVersion, "3.1.4")
    }

    /// The reveal's events keep the version of its own entry, so its numbers stay comparable across releases.
    func test_theSyncReveal_isCountedUnderItsOwnVersion_whileTheCardsEntryIsMarkedSeen() async throws {
        store.lastSeenVersion = "3.0.1"
        let analytics = AnalyticsLibrarySpy()
        let presenter = PresenterFake()
        let sut = WhatsNewControllerFactory.make(analytics: analytics, launchVersion: .update(from: "3.0.2", to: "3.1.4"))
        let versions = await sut.versionsToPresent(in: AppWhatsNewController.bundledWhatsNew())
        sut.present(versions, from: presenter, onChooseAnotherIcon: nil)

        try XCTUnwrap(presenter.presentedController as? SyncRevealViewController).rootView.onNotNow()

        XCTAssertEqual(analytics.events, [
            .init(name: "PresentingWhatsNew", value: "3.1.4,3.1"),
            .init(name: "PresentingSyncReveal", value: "3.1"),
            .init(name: "SyncRevealNotNow", value: "3.1"),
        ])
        XCTAssertEqual(store.lastSeenVersion, "3.1.4")
    }

    func test_someoneWhoSawTheCard_isNotShownItAgain() async {
        store.lastSeenVersion = "3.1.4"
        let sut = WhatsNewControllerFactory.make(launchVersion: .update(from: "3.1.4", to: "3.1.5"))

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
