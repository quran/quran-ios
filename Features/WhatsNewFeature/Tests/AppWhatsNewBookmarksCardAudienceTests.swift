//
//  AppWhatsNewBookmarksCardAudienceTests.swift
//

import Analytics
import AnalyticsFake
import AppMigrator
import AuthenticationClient
import AuthenticationClientFake
import UIKit
import XCTest
@testable import LegacyDataMigration
@testable import WhatsNewFeature

/// Who sees the "Bookmarks Have Changed" card on updating to 3.1.4, with the bundled `whats-new.plist`.
///
/// The card is for people who used the app before 3.1. A last seen What's New version older than 3.1 says so
/// for certain. A person already at 3.1 may have installed it fresh, so they get the card only when page
/// bookmarks or highlights from 3.0 were brought over on this device; otherwise they see nothing and end at
/// 3.1.4 as seen.
@MainActor
final class AppWhatsNewBookmarksCardAudienceTests: XCTestCase {
    // MARK: Internal

    override func setUp() async throws {
        try await super.setUp()
        AppWhatsNewVersionStore.reset()
        LegacyImportPreferences.reset()
    }

    override func tearDown() async throws {
        AppWhatsNewVersionStore.reset()
        LegacyImportPreferences.reset()
        try await super.tearDown()
    }

    // MARK: Already on 3.1

    func test_on3_1_withPageBookmarksFrom3_0_seesTheCardStraightAway() async throws {
        store.lastSeenVersion = "3.1"
        LegacyImportPreferences.shared.hadPageBookmarks = true
        let sut = makeSUT(launchVersion: .update(from: "3.1.3", to: "3.1.4"))

        let versions = await launch(sut)

        XCTAssertEqual(versions.map(\.version), ["3.1.4"])
        XCTAssertEqual(try presentedCards(), [bookmarksCard])
        XCTAssertEqual(store.lastSeenVersion, "3.1.4")
        XCTAssertEqual(analytics.events, [.init(name: "PresentingWhatsNew", value: "3.1.4")])
    }

    func test_on3_1_withHighlightsFrom3_0_seesTheCardStraightAway() async throws {
        store.lastSeenVersion = "3.1"
        LegacyImportPreferences.shared.hadHighlights = true
        let sut = makeSUT(launchVersion: .update(from: "3.1.3", to: "3.1.4"))

        await launch(sut)

        XCTAssertEqual(try presentedCards(), [bookmarksCard])
        XCTAssertEqual(store.lastSeenVersion, "3.1.4")
    }

    /// A fresh install of 3.1 looks the same as an update to 3.1 from a 3.0 with nothing to bring over.
    func test_on3_1_withNothingFrom3_0_seesNothing_andEndsAt3_1_4() async {
        store.lastSeenVersion = "3.1"
        let sut = makeSUT(launchVersion: .update(from: "3.1.3", to: "3.1.4"))

        let versions = await launch(sut)

        XCTAssertEqual(versions.map(\.version), [])
        XCTAssertNil(presenter.presentedController)
        XCTAssertEqual(store.lastSeenVersion, "3.1.4")
        XCTAssertEqual(analytics.events, [])
    }

    func test_on3_1_withNothingFrom3_0_isNotCheckedAgainOnTheNextLaunch() async {
        store.lastSeenVersion = "3.1"
        await launch(makeSUT(launchVersion: .update(from: "3.1.3", to: "3.1.4")))
        let whatsNew = await AppWhatsNewController.bundledWhatsNew()

        let plan = AppWhatsNewPlan(
            whatsNew: whatsNew,
            lastSeenVersion: store.lastSeenVersion,
            launchVersion: .sameVersion(version: "3.1.4"),
            hadBookmarksOrHighlightsIn3_0: false
        )

        guard case .none = plan else {
            return XCTFail("Expected nothing new, got \(plan)")
        }
    }

    // MARK: Updating from 3.0

    func test_from3_0_withDataFrom3_0_seesTheCardAfterNotNow() async throws {
        store.lastSeenVersion = "3.0.1"
        LegacyImportPreferences.shared.hadPageBookmarks = true
        let sut = makeSUT(launchVersion: .update(from: "3.0.2", to: "3.1.4"))

        let versions = await launch(sut)
        try presentedSyncReveal().rootView.onNotNow()

        XCTAssertEqual(versions.map(\.version), ["3.1.4", "3.1"])
        XCTAssertEqual(try presentedCards(), [bookmarksCard])
        XCTAssertEqual(store.lastSeenVersion, "3.1.4")
        // The reveal is counted under its own entry's version, so its numbers stay comparable across releases.
        XCTAssertEqual(analytics.events, [
            .init(name: "PresentingWhatsNew", value: "3.1.4,3.1"),
            .init(name: "PresentingSyncReveal", value: "3.1"),
            .init(name: "SyncRevealNotNow", value: "3.1"),
        ])
    }

    func test_from3_0_withNothingFrom3_0_seesTheCardAfterNotNow() async throws {
        store.lastSeenVersion = "3.0.1"
        let sut = makeSUT(launchVersion: .update(from: "3.0.2", to: "3.1.4"))

        await launch(sut)
        try presentedSyncReveal().rootView.onNotNow()

        XCTAssertEqual(try presentedCards(), [bookmarksCard])
        XCTAssertEqual(store.lastSeenVersion, "3.1.4")
        XCTAssertEqual(analytics.events, [
            .init(name: "PresentingWhatsNew", value: "3.1.4,3.1"),
            .init(name: "PresentingSyncReveal", value: "3.1"),
            .init(name: "SyncRevealNotNow", value: "3.1"),
        ])
    }

    /// Sign In leaves What's New for the sign-in, with or without data from 3.0.
    func test_from3_0_whoSignsIn_seesNoCard_andEndsAt3_1_4() async throws {
        for hadPageBookmarks in [true, false] {
            AppWhatsNewVersionStore.reset()
            store.lastSeenVersion = "3.0.1"
            LegacyImportPreferences.shared.hadPageBookmarks = hadPageBookmarks
            let authenticationClient = AuthenticationClientFake()
            authenticationClient.authenticationStateAfterLogin = .authenticated
            let presenter = PresenterFake()
            let sut = makeSUT(authenticationClient: authenticationClient, launchVersion: .update(from: "3.0.2", to: "3.1.4"))

            await launch(sut, from: presenter)
            try XCTUnwrap(presenter.presentedController as? SyncRevealViewController).rootView.onSignIn()
            await waitUntil { authenticationClient.authenticationStateValue == .authenticated }

            let person = hadPageBookmarks ? "with page bookmarks from 3.0" : "with nothing from 3.0"
            XCTAssertNil(presenter.presentedController, person)
            XCTAssertEqual(authenticationClient.events.filter { $0 == .login }.count, 1, person)
            XCTAssertEqual(store.lastSeenVersion, "3.1.4", person)
        }
    }

    func test_from3_0_signedIn_withDataFrom3_0_skipsTheSyncReveal_andSeesTheCard() async throws {
        store.lastSeenVersion = "3.0.1"
        LegacyImportPreferences.shared.hadHighlights = true
        let sut = makeSUT(authenticationClient: signedInClient(), launchVersion: .update(from: "3.0.2", to: "3.1.4"))

        let versions = await launch(sut)

        XCTAssertEqual(versions.map(\.version), ["3.1.4"])
        XCTAssertEqual(try presentedCards(), [bookmarksCard])
        XCTAssertEqual(store.lastSeenVersion, "3.1.4")
    }

    func test_from3_0_signedIn_withNothingFrom3_0_skipsTheSyncReveal_andSeesTheCard() async throws {
        store.lastSeenVersion = "3.0.1"
        let sut = makeSUT(authenticationClient: signedInClient(), launchVersion: .update(from: "3.0.2", to: "3.1.4"))

        let versions = await launch(sut)

        XCTAssertEqual(versions.map(\.version), ["3.1.4"])
        XCTAssertEqual(try presentedCards(), [bookmarksCard])
        XCTAssertEqual(store.lastSeenVersion, "3.1.4")
        XCTAssertEqual(analytics.events, [
            .init(name: "SyncRevealSkippedSignedIn", value: "3.1"),
            .init(name: "PresentingWhatsNew", value: "3.1.4"),
        ])
    }

    // MARK: Updating from 2.6 or older

    func test_from2_6_2_seesTheCardAfterNotNow() async throws {
        store.lastSeenVersion = "2.6.2"
        let sut = makeSUT(launchVersion: .update(from: "2.6.8", to: "3.1.4"))

        await launch(sut)
        try presentedSyncReveal().rootView.onNotNow()

        XCTAssertEqual(try presentedCards(), [bookmarksCard])
        XCTAssertEqual(store.lastSeenVersion, "3.1.4")
    }

    func test_from2_6_2_signedIn_seesTheCardAfterTheAppIconReveal() async throws {
        store.lastSeenVersion = "2.6.2"
        let sut = makeSUT(authenticationClient: signedInClient(), launchVersion: .update(from: "2.6.8", to: "3.1.4"))

        let versions = await launch(sut)
        try XCTUnwrap(presenter.presentedController as? AppIconRevealViewController).rootView.onContinue()

        XCTAssertEqual(versions.map(\.reveal), [nil, .appIcon])
        XCTAssertEqual(try presentedCards(), [bookmarksCard])
        XCTAssertEqual(store.lastSeenVersion, "3.1.4")
        XCTAssertEqual(analytics.events, [
            .init(name: "SyncRevealSkippedSignedIn", value: "3.1"),
            .init(name: "PresentingWhatsNew", value: "3.1.4,3.0.1"),
            .init(name: "PresentingAppIconReveal", value: "3.0.1"),
            .init(name: "AppIconRevealContinue", value: "3.0.1"),
        ])
    }

    func test_fromBefore2_6_2_seesTheCardAboveTheOlderCards() async throws {
        store.lastSeenVersion = "2.6.1"
        let sut = makeSUT(launchVersion: .update(from: "2.6.1", to: "3.1.4"))

        await launch(sut)
        try presentedSyncReveal().rootView.onNotNow()

        XCTAssertEqual(try presentedCards(), [bookmarksCard] + cardsOf2_6_2)
        XCTAssertEqual(store.lastSeenVersion, "3.1.4")
    }

    /// An update from a version that predates What's New has no last seen version.
    func test_fromBeforeWhatsNew_seesTheCardAboveTheOlderCards() async throws {
        let sut = makeSUT(launchVersion: .update(from: "1.19.0", to: "3.1.4"))

        await launch(sut)
        try presentedSyncReveal().rootView.onNotNow()

        XCTAssertEqual(try presentedCards(), [bookmarksCard] + cardsOf2_6_2)
        XCTAssertEqual(store.lastSeenVersion, "3.1.4")
    }

    // MARK: New install, and after the card

    func test_newInstall_seesNothing_andEndsAt3_1_4() async {
        let sut = makeSUT(launchVersion: .firstLaunch(version: "3.1.4"))

        let versions = await launch(sut)

        XCTAssertEqual(versions.map(\.version), [])
        XCTAssertNil(presenter.presentedController)
        XCTAssertEqual(store.lastSeenVersion, "3.1.4")
        XCTAssertEqual(analytics.events, [])
    }

    /// `make run-example-whats-new` launches with `-whats-new.seen-version 0`, also on a first launch.
    func test_firstLaunchWithTheSeenVersionArgument_showsTheCard() async throws {
        store.lastSeenVersion = "0"
        let sut = makeSUT(launchVersion: .firstLaunch(version: "3.1.4"))

        await launch(sut)
        try presentedSyncReveal().rootView.onNotNow()

        XCTAssertEqual(try presentedCards(), [bookmarksCard] + cardsOf2_6_2)
        XCTAssertEqual(store.lastSeenVersion, "3.1.4")
    }

    func test_withDataFrom3_0_whoSawTheCard_isNotShownItAgain() async {
        store.lastSeenVersion = "3.1.4"
        LegacyImportPreferences.shared.hadPageBookmarks = true
        LegacyImportPreferences.shared.hadHighlights = true
        let sut = makeSUT(launchVersion: .update(from: "3.1.4", to: "3.1.5"))

        let versions = await launch(sut)

        XCTAssertEqual(versions.map(\.version), [])
        XCTAssertNil(presenter.presentedController)
        XCTAssertEqual(store.lastSeenVersion, "3.1.4")
    }

    // MARK: Cards for an audience, in any entry

    func test_bundledCards_onlyTheBookmarksCardHasAnAudience() async {
        let whatsNew = await AppWhatsNewController.bundledWhatsNew()

        let cardsWithAnAudience = whatsNew.versions.flatMap(\.items).filter { $0.audience != nil }

        XCTAssertEqual(cardsWithAnAudience.map(\.title), [bookmarksCard])
        XCTAssertEqual(cardsWithAnAudience.map(\.audience), [.usedTheAppBefore3_1])
    }

    /// TestFlight builds bump the sync reveal's entry above the card's. Who the card is for goes by the
    /// last seen version, not by which entries are unseen.
    func test_aBumpedSyncReveal_stillLeadsToTheCard_forAnUpdateFrom3_0() async throws {
        store.lastSeenVersion = "3.0.1"
        let sut = makeSUT(launchVersion: .update(from: "3.0.2", to: "3.1.4"))

        let versions = await sut.versionsToPresent(in: whatsNewWithABumpedSyncReveal)
        sut.present(versions, from: presenter, onChooseAnotherIcon: nil)
        try presentedSyncReveal().rootView.onNotNow()

        XCTAssertEqual(try presentedCards(), [bookmarksCard])
        XCTAssertEqual(store.lastSeenVersion, "3.1.5")
    }

    func test_aBumpedSyncReveal_bringsNoCard_toSomeoneOn3_1_withNothingFrom3_0() async throws {
        store.lastSeenVersion = "3.1"
        let sut = makeSUT(launchVersion: .update(from: "3.1.3", to: "3.1.4"))

        let versions = await sut.versionsToPresent(in: whatsNewWithABumpedSyncReveal)
        sut.present(versions, from: presenter, onChooseAnotherIcon: nil)
        try presentedSyncReveal().rootView.onNotNow()

        XCTAssertNil(presenter.presentedController, "Nothing follows the reveal")
        XCTAssertEqual(store.lastSeenVersion, "3.1.5")
    }

    func test_anEntryWithNothingForThisPerson_leavesALaterEntryToShowAsUsual() async throws {
        store.lastSeenVersion = "3.1"
        let cardOnly = WhatsNewVersion(version: "3.1.4", items: [item("new.bookmarks_changed", audience: .usedTheAppBefore3_1)], reveal: nil)
        let later = WhatsNewVersion(version: "3.2", items: [item("new.audio_controls")], reveal: nil)
        _ = await makeSUT(launchVersion: .update(from: "3.1.3", to: "3.1.4"))
            .versionsToPresent(in: AppWhatsNew(versions: [cardOnly]))
        XCTAssertEqual(store.lastSeenVersion, "3.1.4")
        let sut = makeSUT(launchVersion: .update(from: "3.1.4", to: "3.2"))

        let versions = await sut.versionsToPresent(in: AppWhatsNew(versions: [later, cardOnly]))
        sut.present(versions, from: presenter, onChooseAnotherIcon: nil)

        XCTAssertEqual(versions.map(\.version), ["3.2"])
        XCTAssertEqual(try presentedCards(), ["new.audio_controls"])
        XCTAssertEqual(store.lastSeenVersion, "3.2")
    }

    func test_anEntry_keepsItsCardsForEveryone_whenACardForAnAudienceIsLeftOut() async throws {
        store.lastSeenVersion = "3.1"
        let mixed = WhatsNewVersion(
            version: "3.1.4",
            items: [item("new.bookmarks_changed", audience: .usedTheAppBefore3_1), item("new.audio_controls")],
            reveal: nil
        )
        let sut = makeSUT(launchVersion: .update(from: "3.1.3", to: "3.1.4"))

        let versions = await sut.versionsToPresent(in: AppWhatsNew(versions: [mixed]))
        sut.present(versions, from: presenter, onChooseAnotherIcon: nil)

        XCTAssertEqual(try presentedCards(), ["new.audio_controls"])
        XCTAssertEqual(store.lastSeenVersion, "3.1.4")
        XCTAssertEqual(analytics.events, [.init(name: "PresentingWhatsNew", value: "3.1.4")])
    }

    // MARK: Private

    private let store = AppWhatsNewVersionStore()
    private let analytics = AnalyticsLibrarySpy()
    private let presenter = PresenterFake()

    private let bookmarksCard = "new.bookmarks_changed"
    private let cardsOf2_6_2 = [
        "new.reading_layouts",
        "new.experimental_indopak",
        "new.audio_controls",
        "new.notes_updates",
        "new.navigation_updates",
        "new.translation_update",
    ]

    private var whatsNewWithABumpedSyncReveal: AppWhatsNew {
        AppWhatsNew(versions: [
            WhatsNewVersion(version: "3.1.5", items: [], reveal: .sync),
            WhatsNewVersion(version: "3.1.4", items: [item(bookmarksCard, audience: .usedTheAppBefore3_1)], reveal: nil),
        ])
    }

    private func makeSUT(
        authenticationClient: any AuthenticationClient = AuthenticationClientFake(),
        launchVersion: LaunchVersionUpdate
    ) -> AppWhatsNewController {
        WhatsNewControllerFactory.make(
            analytics: analytics,
            authenticationClient: authenticationClient,
            launchVersion: launchVersion
        )
    }

    private func signedInClient() -> AuthenticationClientFake {
        let authenticationClient = AuthenticationClientFake()
        authenticationClient.authenticationStateValue = .authenticated
        return authenticationClient
    }

    private func item(_ title: String, audience: WhatsNewAudience? = nil) -> WhatsNewItem {
        WhatsNewItem(title: title, subtitle: "\(title).details", image: "book", tags: nil, audience: audience)
    }

    /// Decides and presents as a launch does, with the bundled `whats-new.plist`.
    @discardableResult
    private func launch(_ sut: AppWhatsNewController, from presenter: PresenterFake? = nil) async -> [WhatsNewVersion] {
        let versions = await sut.versionsToPresent(in: AppWhatsNewController.bundledWhatsNew())
        if !versions.isEmpty {
            sut.present(versions, from: presenter ?? self.presenter, onChooseAnotherIcon: nil)
        }
        return versions
    }

    private func presentedSyncReveal() throws -> SyncRevealViewController {
        try XCTUnwrap(presenter.presentedController as? SyncRevealViewController)
    }

    /// The titles of the cards in the presented feature list.
    private func presentedCards() throws -> [String] {
        let navigationController = try XCTUnwrap(presenter.presentedController as? UINavigationController)
        let features = try XCTUnwrap(navigationController.viewControllers.first as? AppWhatsNewViewController)
        return features.rootView.items.map(\.title)
    }

    /// Lets the sign-in task run until `condition` holds.
    private func waitUntil(_ condition: () -> Bool) async {
        for _ in 0 ..< 100 where !condition() {
            await Task.yield()
        }
    }
}
