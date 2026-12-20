#if QURAN_SYNC
import Analytics
import AuthenticationClient
import Foundation

public enum QuranSyncAuthenticationSource: String, Sendable {
    case settings
    case accountSync = "account_sync"
    case noteSavedToast = "note_saved_toast"
    case collectionCreatedToast = "collection_created_toast"
    case whatsNew = "whats_new"
}

public extension AnalyticsLibrary {
    func quranSyncSignIn(from source: QuranSyncAuthenticationSource) {
        logEvent("QuranSyncSignIn", value: source.rawValue)
    }

    /// Logs how a sign-in that ``quranSyncSignIn(from:)`` started ended.
    func quranSyncSignInResult(
        _ result: QuranSyncSignInResult,
        from source: QuranSyncAuthenticationSource,
        duration: TimeInterval
    ) {
        var parameters: [String: AnalyticsValue] = [
            "source": .string(source.rawValue),
            "outcome": .string(result.outcome),
            "duration_seconds": .int(Int(max(duration, 0))),
        ]
        if case let .failed(error) = result {
            parameters["error_kind"] = .string(error.analyticsKind)
            if let underlyingError = error.underlyingError {
                let nsError = underlyingError as NSError
                parameters["error_domain"] = .string(AnalyticsSettingValue.limited(nsError.domain))
                parameters["error_code"] = .int(nsError.code)
                if let oauthError = QuranSyncSignInResult.oauthError(in: nsError) {
                    parameters["oauth_error"] = .string(oauthError)
                }
            }
        }
        logEvent("QuranSyncSignInResult", parameters: parameters)
    }

    func quranSyncSignOut(from source: QuranSyncAuthenticationSource) {
        logEvent("QuranSyncSignOut", value: source.rawValue)
    }

    func quranSyncSignInNudgeShown(from source: QuranSyncAuthenticationSource) {
        logEvent("QuranSyncSignInNudgeShown", value: source.rawValue)
    }

    func quranSyncSignInNudgeDismissed(from source: QuranSyncAuthenticationSource) {
        logEvent("QuranSyncSignInNudgeDismissed", value: source.rawValue)
    }
}

/// How a sign-in ended.
public enum QuranSyncSignInResult {
    /// The user is signed in.
    case signedIn
    /// The sign-in finished without error, yet no one is signed in.
    case notSignedIn
    /// The user closed the sign-in page.
    case cancelled
    case failed(AuthenticationClientError)

    // MARK: Internal

    var outcome: String {
        switch self {
        case .signedIn: "success"
        case .notSignedIn: "not_signed_in"
        case .cancelled: "cancelled"
        case .failed: "failed"
        }
    }

    /// The OAuth error code the server sent, such as `request_forbidden`, which MobileSync passes as the
    /// error's description. Any other description is left out: it can be localized prose or carry details
    /// that don't belong in analytics.
    static func oauthError(in error: NSError) -> String? {
        let description = error.localizedDescription
        guard description.range(of: "^[a-z][a-z0-9_]{0,63}$", options: .regularExpression) != nil else {
            return nil
        }
        return description
    }
}

private extension AuthenticationClientError {
    var analyticsKind: String {
        switch self {
        case .cancelled: "cancelled"
        case .notAuthenticated: "not_authenticated"
        case .networkFailure: "network"
        case .authenticationFailed: "authentication"
        }
    }
}
#endif
