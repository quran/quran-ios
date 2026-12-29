
import Analytics
import AnalyticsFake
import AnnotationsService
import AppDependencies
import AppDependenciesFake
import AppIconFeature
import AudioDownloadsFeature
import AuthenticationClient
import AuthenticationClientFake
import Combine
import CoreDataPersistence
import CoreDataPersistenceTestSupport
import FeaturesSupport
import Foundation
import HelpFeature
import LegacyDataPersistence
import MobileCore
import MobileCoreTestSupport
import ReadingSelectorFeature
import SettingsService
import TranslationsFeature
import UIKit
import XCTest
@testable import LegacyDataMigration
@testable import SettingsFeature

@MainActor
final class SettingsRootViewModelTests: XCTestCase {
    // MARK: Internal

    override func setUp() async throws {
        try await super.setUp()
        try await database.reset()
        LegacyImportPreferences.reset()
        SyncSignInNudgePreferences.shared.reset()
    }

    override func tearDown() async throws {
        try await database.reset()
        LegacyImportPreferences.reset()
        SyncSignInNudgePreferences.shared.reset()
        try await super.tearDown()
    }

    // MARK: Restoring the session

    func test_accountState_isUnknown_untilTheFirstUpdate() async {
        let client = AuthenticationClientFake(restoringSession: true)
        client.restoreStateResult = .success(.authenticated)
        client.authenticationStateValue = .authenticated
        let sut = makeSUT(authenticationClient: client)
        var states: [QuranComAccountState] = []
        let recording = sut.$accountState.sink { states.append($0) }
        let observation = Task { await sut.observeAuthentication() }

        // MobileSync has read the stored session.
        client.loggedInUserValue = makeUser(email: "user@example.com")

        await waitUntil(sut.$accountState) { $0 == .signedIn(makeUser(email: "user@example.com")) }
        // A signed-in user never sees the signed-out card first.
        XCTAssertEqual(states, [.unknown, .signedIn(makeUser(email: "user@example.com"))])
        observation.cancel()
        recording.cancel()
    }

    func test_observeAuthentication_showsUser_beforeRestoreFinishes() async {
        let client = AuthenticationClientFake()
        // Such as a token refresh waiting on the network.
        let (restoreCanFinish, restoreFinished) = AsyncStream<Void>.makeStream()
        client.restoreStateWaitsFor = restoreCanFinish
        client.authenticationStateValue = .authenticated
        client.loggedInUserValue = makeUser(email: "user@example.com")
        let sut = makeSUT(authenticationClient: client)
        let ended = expectation(description: "Observation ended")
        let observation = Task {
            await sut.observeAuthentication()
            ended.fulfill()
        }

        await waitUntil(sut.$accountState) { $0 == .signedIn(makeUser(email: "user@example.com")) }

        restoreFinished.finish()
        observation.cancel()
        await fulfillment(of: [ended], timeout: 5)
        XCTAssertTrue(client.events.contains(.restoreState))
    }

    func test_observeAuthentication_showsSignedOut_whenClientIsMissing() async {
        let sut = makeSUT(authenticationClient: nil)

        // The unavailable client's updates report no user once, then end.
        await sut.observeAuthentication()

        XCTAssertEqual(sut.accountState, .signedOut)
    }

    func test_observeAuthentication_showsRestoredSignedOut_whenUpdatesFailBeforeTheFirstUser() async {
        let client = AuthenticationClientFake(restoringSession: true)
        // Failing the updates first ends the observation before any update.
        client.failLoggedInUserUpdates(with: NSError(domain: "test", code: 1))
        let sut = makeSUT(authenticationClient: client)

        await sut.observeAuthentication()

        XCTAssertEqual(sut.accountState, .signedOut)
    }

    func test_observeAuthentication_showsRestoredSignedIn_whenUpdatesFailBeforeTheFirstUser() async {
        let client = AuthenticationClientFake(restoringSession: true)
        client.failLoggedInUserUpdates(with: NSError(domain: "test", code: 1))
        // MobileSync reports signed out while it reads the stored session; the restore waits for it.
        client.authenticationStateValue = .notAuthenticated
        client.restoreStateResult = .success(.authenticated)
        let sut = makeSUT(authenticationClient: client)

        await sut.observeAuthentication()

        XCTAssertEqual(sut.accountState, .signedIn(nil))
    }

    func test_observeAuthentication_showsUser_afterRestoringSignedInSession() async {
        let client = AuthenticationClientFake()
        client.restoreStateResult = .success(.authenticated)
        client.authenticationStateValue = .authenticated
        client.loggedInUserValue = makeUser(email: "user@example.com")
        let sut = makeSUT(authenticationClient: client)

        let observation = Task { await sut.observeAuthentication() }

        await waitUntil(sut.$accountState) { $0 == .signedIn(makeUser(email: "user@example.com")) }
        observation.cancel()
    }

    func test_observeAuthentication_showsUser_whenRestoreFails() async {
        let client = AuthenticationClientFake()
        client.restoreStateResult = .failure(.notAuthenticated(underlying: NSError(domain: "test", code: 1)))
        client.authenticationStateValue = .authenticated
        client.loggedInUserValue = makeUser(email: "user@example.com")
        let sut = makeSUT(authenticationClient: client)

        let observation = Task { await sut.observeAuthentication() }

        await waitUntil(sut.$accountState) { $0 == .signedIn(makeUser(email: "user@example.com")) }
        observation.cancel()
    }

    // MARK: Observing the signed-in user

    func test_observeAuthentication_showsUpdatedUser_whileSignedIn() async {
        let client = AuthenticationClientFake()
        client.restoreStateResult = .success(.authenticated)
        client.authenticationStateValue = .authenticated
        client.loggedInUserValue = makeUser(email: "old@example.com")
        let sut = makeSUT(authenticationClient: client)
        let observation = Task { await sut.observeAuthentication() }
        await waitUntil(sut.$accountState) { $0.email == "old@example.com" }

        // Such as a token refresh that updates the profile.
        client.loggedInUserValue = makeUser(email: "new@example.com")

        await waitUntil(sut.$accountState) { $0 == .signedIn(makeUser(email: "new@example.com")) }
        observation.cancel()
    }

    func test_observeAuthentication_keepsShownUser_whenSignedInSessionHasNoUser() async {
        let client = AuthenticationClientFake()
        let sut = makeSUT(authenticationClient: client)
        var emails: [String?] = []
        let recording = sut.$accountState.map(\.email).removeDuplicates().sink { emails.append($0) }
        let observation = await startObservingSignIn(sut, client: client, email: "user@example.com")

        // A session stored before MobileSync kept the profile has no user until its next token refresh.
        client.loggedInUserValue = nil
        client.loggedInUserValue = makeUser(email: "refreshed@example.com")

        await waitUntil(sut.$accountState) { $0 == .signedIn(makeUser(email: "refreshed@example.com")) }
        XCTAssertEqual(emails, [nil, "user@example.com", "refreshed@example.com"])
        observation.cancel()
        recording.cancel()
    }

    func test_observeAuthentication_showsSignedOut_whenSessionEnds() async {
        let client = AuthenticationClientFake()
        let sut = makeSUT(authenticationClient: client)
        let observation = await startObservingSignIn(sut, client: client, email: "user@example.com")

        client.authenticationStateValue = .notAuthenticated
        client.loggedInUserValue = nil

        await waitUntil(sut.$accountState) { $0 == .signedOut }
        XCTAssertNil(sut.error)
        observation.cancel()
    }

    func test_observeAuthentication_staysSignedOut_whenSignedOutSessionReportsUser() async {
        let client = AuthenticationClientFake()
        let sut = makeSUT(authenticationClient: client)
        let ended = expectation(description: "Observation ended")
        let observation = await startObservingSignIn(sut, client: client, email: "user@example.com", ended: ended)
        client.authenticationStateValue = .notAuthenticated
        client.loggedInUserValue = nil
        await waitUntil(sut.$accountState) { $0 == .signedOut }

        client.loggedInUserValue = makeUser(email: "stale@example.com")
        // Failing the updates after the user ends the observation once the user is handled.
        client.failLoggedInUserUpdates(with: NSError(domain: "test", code: 1))

        await fulfillment(of: [ended], timeout: 5)
        XCTAssertEqual(sut.accountState, .signedOut)
        observation.cancel()
    }

    func test_observeAuthentication_endsWhenCancelled() async {
        let client = AuthenticationClientFake()
        let sut = makeSUT(authenticationClient: client)
        let ended = expectation(description: "Observation ended")
        let observation = await startObservingSignIn(sut, client: client, email: "user@example.com", ended: ended)

        observation.cancel()

        await fulfillment(of: [ended], timeout: 5)
        client.loggedInUserValue = makeUser(email: "later@example.com")
        XCTAssertEqual(sut.currentUserEmail, "user@example.com")
    }

    func test_observeAuthentication_keepsShownUser_whenUpdatesFail() async {
        let client = AuthenticationClientFake()
        let sut = makeSUT(authenticationClient: client)
        let ended = expectation(description: "Observation ended")
        let observation = await startObservingSignIn(sut, client: client, email: "user@example.com", ended: ended)

        client.failLoggedInUserUpdates(with: NSError(domain: "test", code: 1))

        await fulfillment(of: [ended], timeout: 5)
        XCTAssertEqual(sut.accountState, .signedIn(makeUser(email: "user@example.com")))
        XCTAssertNil(sut.error)
        observation.cancel()
    }

    func test_observeAuthentication_endsQuietly_whenUpdatesAreCancelled() async {
        let client = AuthenticationClientFake()
        let sut = makeSUT(authenticationClient: client)
        let ended = expectation(description: "Observation ended")
        let observation = await startObservingSignIn(sut, client: client, email: "user@example.com", ended: ended)

        // The MobileSync updates throw CancellationError when their task is cancelled.
        client.failLoggedInUserUpdates(with: CancellationError())

        await fulfillment(of: [ended], timeout: 5)
        XCTAssertEqual(sut.accountState, .signedIn(makeUser(email: "user@example.com")))
        XCTAssertNil(sut.error)
        observation.cancel()
    }

    func test_observeAuthentication_staysSignedOut_afterSigningOutFromSettings() async {
        let client = AuthenticationClientFake()
        let sut = makeSUT(authenticationClient: client)
        let ended = expectation(description: "Observation ended")
        let observation = await startObservingSignIn(sut, client: client, email: "user@example.com", ended: ended)

        try? await sut.signOutOfQuranCom(from: .accountSync)
        // Failing the updates ends the observation once the signed-out update is handled.
        client.failLoggedInUserUpdates(with: NSError(domain: "test", code: 1))

        await fulfillment(of: [ended], timeout: 5)
        XCTAssertEqual(sut.accountState, .signedOut)
        XCTAssertNil(sut.error)
        observation.cancel()
    }

    // MARK: Signing in and out

    /// Also covers an observation that already ended after an error, so the card never stays signed out.
    func test_login_updatesAuthenticationState_whenNotObserving() async {
        let client = AuthenticationClientFake()
        client.authenticationStateValue = .authenticated
        let analytics = AnalyticsLibrarySpy()
        let navigationController = UINavigationController()
        let sut = makeSUT(
            analytics: analytics,
            authenticationClient: client,
            navigationController: navigationController
        )

        await sut.loginToQuranCom()

        XCTAssertEqual(sut.accountState, .signedIn(nil))
        XCTAssertEqual(analytics.events, [.init(name: "QuranSyncSignIn", value: "settings")])
        XCTAssertNil(sut.error)
    }

    func test_login_stopsTheSignInReminder() async {
        let client = AuthenticationClientFake()
        client.authenticationStateAfterLogin = .authenticated
        let navigationController = UINavigationController()
        let sut = makeSUT(authenticationClient: client, navigationController: navigationController)

        await sut.loginToQuranCom()

        let toast = await makeSignedOutSignInNudge().toast(after: .note)
        XCTAssertNil(toast)
    }

    func test_cancelledOrFailedLogin_keepsTheSignInReminder() async {
        let results: [AuthenticationClientError] = [.cancelled, .networkFailure(underlying: URLError(.notConnectedToInternet))]
        for error in results {
            SyncSignInNudgePreferences.shared.reset()
            let client = AuthenticationClientFake()
            client.loginResult = .failure(error)
            let navigationController = UINavigationController()
            let sut = makeSUT(authenticationClient: client, navigationController: navigationController)

            await sut.loginToQuranCom()

            let toast = await makeSignedOutSignInNudge().toast(after: .note)
            XCTAssertNotNil(toast, "\(error)")
        }
    }

    func test_login_showsSignedInUser_whileObserving() async {
        let client = AuthenticationClientFake()
        client.authenticationStateAfterLogin = .authenticated
        client.loggedInUserAfterLogin = makeUser(email: "user@example.com")
        let navigationController = UINavigationController()
        let sut = makeSUT(authenticationClient: client, navigationController: navigationController)
        let observation = await startObservingSignedOut(sut, client: client)

        await sut.loginToQuranCom()

        await waitUntil(sut.$accountState) { $0 == .signedIn(makeUser(email: "user@example.com")) }
        XCTAssertNil(sut.error)
        observation.cancel()
    }

    func test_login_neverShowsSignedInWithoutUser_whenUserArrivesAfterLogin() async {
        let client = AuthenticationClientFake()
        client.authenticationStateAfterLogin = .authenticated
        let navigationController = UINavigationController()
        let sut = makeSUT(authenticationClient: client, navigationController: navigationController)
        let observation = await startObservingSignedOut(sut, client: client)
        var cards: [String] = []
        let signedIn = expectation(description: "Card shows the signed-in user")
        signedIn.assertForOverFulfill = false
        // SwiftUI renders the card once the main actor finishes its current turn, so sample it then.
        let recording = sut.objectWillChange.receive(on: DispatchQueue.main).sink { _ in
            MainActor.assumeIsolated {
                let card = switch sut.accountState {
                case .unknown: "unknown"
                case .signedOut: "signed out"
                case .signedIn(let user): "signed in, \(user?.email ?? "no email")"
                }
                cards.append(card)
                if card == "signed in, user@example.com" {
                    signedIn.fulfill()
                }
            }
        }

        await sut.loginToQuranCom()
        client.loggedInUserValue = makeUser(email: "user@example.com")

        await fulfillment(of: [signedIn], timeout: 5)
        XCTAssertFalse(cards.contains("signed in, no email"), "\(cards)")
        observation.cancel()
        recording.cancel()
    }

    func test_login_doesNotSetErrorWhenLoginCompletesWithoutAuthentication() async {
        let client = AuthenticationClientFake()
        let navigationController = UINavigationController()
        let sut = makeSUT(authenticationClient: client, navigationController: navigationController)

        await sut.loginToQuranCom()

        XCTAssertEqual(sut.accountState, .signedOut)
        XCTAssertNil(sut.error)
    }

    func test_login_doesNotSetErrorWhenUserCancels() async {
        let client = AuthenticationClientFake()
        client.loginResult = .failure(.cancelled)
        let navigationController = UINavigationController()
        let sut = makeSUT(authenticationClient: client, navigationController: navigationController)

        await sut.loginToQuranCom()

        XCTAssertEqual(sut.accountState, .unknown)
        XCTAssertNil(sut.error)
    }

    func test_login_setsErrorWhenClientIsMissing() async {
        let navigationController = UINavigationController()
        let sut = makeSUT(authenticationClient: nil, navigationController: navigationController)

        await sut.loginToQuranCom()

        assertClientIsNotAuthenticated(sut.error)
    }

    func test_logout_clearsAuthenticationStateAndEmail() async throws {
        let client = AuthenticationClientFake()
        let analytics = AnalyticsLibrarySpy()
        client.loggedInUserValue = makeUser(email: "user@example.com")
        let sut = makeSUT(analytics: analytics, authenticationClient: client)
        sut.accountState = .signedIn(makeUser(email: "user@example.com"))

        try await sut.signOutOfQuranCom(from: .accountSync)

        XCTAssertEqual(sut.accountState, .signedOut)
        XCTAssertEqual(client.events, [.logout])
        XCTAssertEqual(analytics.events, [.init(name: "QuranSyncSignOut", value: "account_sync")])
        XCTAssertNil(sut.error)
    }

    func test_logout_disablesLegacyImport() async throws {
        let store = TemporaryCoreDataStore()
        let stack = store.stack()
        try stack.write { context in
            let note = context.newNote("Legacy note", modifiedOn: 1)
            note.addToVerses(context.newVerse(sura: 1, ayah: 1))
        }
        let coordinator = LegacyDataImportCoordinator(
            reader: CoreDataLegacyDataReader(stack: stack),
            quranDataService: database.quranDataService
        )
        let sut = makeSUT(authenticationClient: AuthenticationClientFake(), legacyDataImportCoordinator: coordinator)

        try await sut.signOutOfQuranCom(from: .accountSync)
        try await coordinator.importNow()

        let notes = database.quranDataService.notesSequence().makeAsyncIterator()
        let importedNotes = try await notes.next()
        XCTAssertEqual(importedNotes, [])
    }

    func test_logout_forgetsTheReadingBookmarkLastUsed() async throws {
        let likely = LikelyReadingBookmark()
        likely.use(.orange)
        let sut = makeSUT(authenticationClient: AuthenticationClientFake(), likelyReadingBookmark: likely)

        try await sut.signOutOfQuranCom(from: .accountSync)

        XCTAssertNil(likely.lastUsed)
    }

    func test_logout_throwsWhenClientIsMissing() async {
        let sut = makeSUT(authenticationClient: nil)

        do {
            try await sut.signOutOfQuranCom(from: .accountSync)
            XCTFail("Expected signing out to fail")
        } catch {
            assertClientIsNotAuthenticated(error)
        }
    }

    // MARK: Help

    func test_helpRow_opensTheHelpCentersHomePage() {
        var opened: [HelpTopic?] = []
        let sut = makeSUT(authenticationClient: nil, openHelpPage: { opened.append($0) })

        sut.openHelp()

        XCTAssertEqual(opened, [nil])
    }

    func test_learnMoreOnTheSignedOutCard_opensTheHelpPageAboutSigningIn() {
        var opened: [HelpTopic?] = []
        let sut = makeSUT(authenticationClient: nil, openHelpPage: { opened.append($0) })

        sut.openSignInHelp()

        XCTAssertEqual(opened, [.signIn])
    }

    // MARK: Private

    private func makeSignedOutSignInNudge() -> SyncSignInNudge {
        SyncSignInNudge(
            authenticationClient: AuthenticationClientFake(),
            analytics: AnalyticsLibrarySpy(),
            signInViewControllers: { [] }
        )
    }

    private func makeSUT(
        analytics: AnalyticsLibrary = AnalyticsLibrarySpy(),
        authenticationClient: (any AuthenticationClient)?,
        legacyDataImportCoordinator: LegacyDataImportCoordinator? = nil,
        likelyReadingBookmark: LikelyReadingBookmark = LikelyReadingBookmark(),
        navigationController: UINavigationController? = nil,
        openHelpPage: @escaping (HelpTopic?) -> Void = { _ in }
    ) -> SettingsRootViewModel {
        let navigationController = navigationController ?? UINavigationController()
        let container = AppDependenciesFake(authenticationClient: authenticationClient ?? UnavailableAuthenticationClient())
        return SettingsRootViewModel(
            analytics: analytics,
            reviewService: ReviewService(analytics: AnalyticsLibrarySpy()),
            authenticationClient: authenticationClient ?? UnavailableAuthenticationClient(),
            quranDataService: database.quranDataService,
            legacyDataImportCoordinator: legacyDataImportCoordinator ?? container.legacyDataImportCoordinator,
            likelyReadingBookmark: likelyReadingBookmark,
            audioPlaybackBuilder: AudioPlaybackBuilder(),
            audioDownloadsBuilder: AudioDownloadsBuilder(container: container),
            translationsListBuilder: TranslationsListBuilder(container: container),
            readingSelectorBuilder: ReadingSelectorBuilder(container: container),
            diagnosticsBuilder: DiagnosticsBuilder(container: container),
            appIconService: container.appIconService(),
            appIconBuilder: AppIconBuilder(container: container),
            accountSyncBuilder: AccountSyncBuilder(container: container),
            openHelpPage: openHelpPage,
            navigationController: navigationController
        )
    }

    private let database = MobileSyncTestDatabase.shared

    /// Starts observing a client that reports signed in with `email`, which arrives through the updates. Returns
    /// once it shows.
    private func startObservingSignIn(
        _ sut: SettingsRootViewModel,
        client: AuthenticationClientFake,
        email: String,
        ended: XCTestExpectation? = nil
    ) async -> Task<Void, Never> {
        let observation = Task {
            await sut.observeAuthentication()
            ended?.fulfill()
        }
        client.authenticationStateValue = .authenticated
        client.loggedInUserValue = makeUser(email: email)
        await waitUntil(sut.$accountState) { $0 == .signedIn(makeUser(email: email)) }
        return observation
    }

    /// Starts observing a signed-out session over a stale signed-in card, such as a session that ended while
    /// Settings was hidden, and returns once the first update clears the stale user.
    private func startObservingSignedOut(
        _ sut: SettingsRootViewModel,
        client: AuthenticationClientFake
    ) async -> Task<Void, Never> {
        client.restoreStateResult = .success(.authenticated)
        sut.accountState = .signedIn(makeUser(email: "stale@example.com"))
        let observation = Task { await sut.observeAuthentication() }
        await waitUntil(sut.$accountState) { $0 == .signedOut }
        return observation
    }

    private func waitUntil<Value>(
        _ publisher: Published<Value>.Publisher,
        satisfies predicate: @escaping (Value) -> Bool
    ) async {
        let satisfied = expectation(description: "Published value satisfies the predicate")
        let observation = publisher.first(where: predicate).sink { _ in satisfied.fulfill() }
        await fulfillment(of: [satisfied], timeout: 5)
        observation.cancel()
    }

    private func assertClientIsNotAuthenticated(_ error: Error?, file: StaticString = #filePath, line: UInt = #line) {
        guard case .notAuthenticated = error as? AuthenticationClientError else {
            return XCTFail("Expected notAuthenticated, got \(String(describing: error))", file: file, line: line)
        }
    }
}

private extension QuranComAccountState {
    var email: String? {
        if case .signedIn(let user) = self {
            user?.email
        } else {
            nil
        }
    }
}

private func makeUser(email: String?) -> MobileSyncUser {
    MobileSyncUser(
        id: "1",
        firstName: "Test",
        lastName: "User",
        name: "Test User",
        email: email
    )
}
