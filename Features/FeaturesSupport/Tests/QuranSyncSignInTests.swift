#if QURAN_SYNC
import Analytics
import AnalyticsFake
import AuthenticationClient
import AuthenticationClientFake
import UIKit
import XCTest
@testable import FeaturesSupport

@MainActor
final class QuranSyncSignInTests: XCTestCase {
    private let authenticationClient = AuthenticationClientFake()
    private let analytics = AnalyticsLibrarySpy()

    override func setUp() {
        super.setUp()
        SyncSignInNudgePreferences.shared.reset()
    }

    override func tearDown() {
        SyncSignInNudgePreferences.shared.reset()
        super.tearDown()
    }

    func test_signIn_logsSuccess() async throws {
        authenticationClient.authenticationStateAfterLogin = .authenticated

        let state = try await signIn(from: .settings)

        XCTAssertEqual(state, .authenticated)
        XCTAssertEqual(try loggedResult(), [
            "source": .string("settings"),
            "outcome": .string("success"),
        ])
    }

    func test_signIn_logsNotSignedIn_whenLoginEndsSignedOut() async throws {
        _ = try await signIn(from: .whatsNew)

        XCTAssertEqual(try loggedResult(), [
            "source": .string("whats_new"),
            "outcome": .string("not_signed_in"),
        ])
    }

    func test_signIn_logsCancellation() async throws {
        authenticationClient.loginResult = .failure(.cancelled)

        let state = try await signIn(from: .noteSavedToast)

        XCTAssertNil(state)
        XCTAssertEqual(try loggedResult(), [
            "source": .string("note_saved_toast"),
            "outcome": .string("cancelled"),
        ])
    }

    /// MobileSync passes the server's OAuth error, such as Hydra refusing the sign-in, as the description.
    func test_signIn_logsTheOAuthError_whenAuthenticationFails() async throws {
        let underlyingError = NSError(
            domain: "MobileSyncAuth",
            code: 0,
            userInfo: [NSLocalizedDescriptionKey: "request_forbidden"]
        )
        authenticationClient.loginResult = .failure(.authenticationFailed(underlying: underlyingError))

        await XCTAssertThrowsSignIn(from: .settings)

        XCTAssertEqual(try loggedResult(), [
            "source": .string("settings"),
            "outcome": .string("failed"),
            "error_kind": .string("authentication"),
            "error_domain": .string("MobileSyncAuth"),
            "error_code": .int(0),
            "oauth_error": .string("request_forbidden"),
        ])
    }

    func test_signIn_leavesOutDescriptionsThatAreNotOAuthErrors() async throws {
        authenticationClient.loginResult = .failure(.networkFailure(underlying: URLError(.notConnectedToInternet)))

        await XCTAssertThrowsSignIn(from: .settings)

        XCTAssertEqual(try loggedResult(), [
            "source": .string("settings"),
            "outcome": .string("failed"),
            "error_kind": .string("network"),
            "error_domain": .string(NSURLErrorDomain),
            "error_code": .int(URLError.notConnectedToInternet.rawValue),
        ])
    }

    // MARK: Private

    private func signIn(from source: QuranSyncAuthenticationSource) async throws -> AuthenticationState? {
        try await QuranSyncSignIn.signIn(
            on: UIViewController(),
            authenticationClient: authenticationClient,
            analytics: analytics,
            source: source
        )
    }

    private func XCTAssertThrowsSignIn(
        from source: QuranSyncAuthenticationSource,
        file: StaticString = #filePath,
        line: UInt = #line
    ) async {
        do {
            _ = try await signIn(from: source)
            XCTFail("Expected sign in to throw", file: file, line: line)
        } catch {}
    }

    /// The one `QuranSyncSignInResult` logged, without its duration, which depends on the clock.
    private func loggedResult(file: StaticString = #filePath, line: UInt = #line) throws -> [String: AnalyticsValue] {
        let results = analytics.parameterizedEvents(named: "QuranSyncSignInResult")
        XCTAssertEqual(results.count, 1, file: file, line: line)
        var parameters = try XCTUnwrap(results.first, file: file, line: line)
        guard case let .int(seconds) = parameters.removeValue(forKey: "duration_seconds") else {
            XCTFail("Expected duration_seconds", file: file, line: line)
            return parameters
        }
        XCTAssertGreaterThanOrEqual(seconds, 0, file: file, line: line)
        return parameters
    }
}
#endif
