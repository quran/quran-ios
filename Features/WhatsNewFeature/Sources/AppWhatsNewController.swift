//
//  AppWhatsNewController.swift
//  Quran
//
//  Created by Afifi, Mohamed on 10/25/20.
//  Copyright © 2020 Quran.com. All rights reserved.
//

import Analytics
import AppMigrator
import AuthenticationClient
import FeaturesSupport
import HelpFeature
import LegacyDataMigration
import NoorUI
import UIKit
import VLogging

@MainActor
public class AppWhatsNewController {
    // MARK: Lifecycle

    /// - Parameters:
    ///   - launchVersion: How this launch relates to the previous one,
    ///     captured before the launch commits the current app version.
    ///   - appIconCatalog: The app's icons. The app icon reveal shows its default icon.
    ///   - authenticationClient: Signed-in users skip the sync reveal; its Sign In signs in with it.
    ///   - openHelp: Opens a help page over the feature list, for a card with a Learn More button.
    public init(
        analytics: AnalyticsLibrary,
        launchVersion: LaunchVersionUpdate,
        appIconCatalog: AppIconCatalog,
        authenticationClient: any AuthenticationClient,
        openHelp: @escaping @MainActor (HelpTopic, UIViewController) -> Void
    ) {
        self.analytics = analytics
        self.launchVersion = launchVersion
        self.appIconCatalog = appIconCatalog
        self.authenticationClient = authenticationClient
        self.openHelp = openHelp
    }

    // MARK: Public

    /// Presents what's new since the last seen version.
    /// - Parameter onChooseAnotherIcon: Opens the App Icon list after the reveal dismisses.
    ///   The reveal offers "Choose Another Icon" only when it is set.
    public func presentWhatsNewIfNeeded(from parent: UIViewController, onChooseAnotherIcon: (() -> Void)?) {
        Task { [weak parent] in
            let whatsNew = await Self.bundledWhatsNew()
            let versions = await versionsToPresent(in: whatsNew)
            guard let parent, !versions.isEmpty else {
                logger.info("Ignoring whats new")
                return
            }
            present(versions, from: parent, onChooseAnotherIcon: onChooseAnotherIcon)
        }
    }

    // MARK: Internal

    /// Applies the show rules and returns the versions to present.
    /// A fresh install records every version as seen and presents nothing.
    /// Signed-in users skip the sync reveal, and a card for an audience shows only to a person in it.
    ///
    /// When nothing is left to show, the unseen versions are recorded as seen and nothing is presented.
    /// Otherwise a version with nothing left stays in the list, so it is marked as seen with the rest.
    func versionsToPresent(in whatsNew: AppWhatsNew) async -> [WhatsNewVersion] {
        let plan = AppWhatsNewPlan(
            whatsNew: whatsNew,
            lastSeenVersion: store.lastSeenVersion,
            launchVersion: launchVersion,
            audiences: audiences
        )
        switch plan {
        case .none:
            return []
        case .markSeen(let version):
            logger.info("WhatsNew: first launch, marking \(version) as seen")
            store.lastSeenVersion = version
            return []
        case .present(let versions):
            let versions = await skippingSyncRevealIfSignedIn(versions)
            guard versions.contains(where: \.showsSomething) else {
                if let version = versions.latestVersion {
                    logger.info("WhatsNew: nothing to show this person, marking \(version) as seen")
                    markSeen(version)
                }
                return []
            }
            return versions
        }
    }

    /// Loads `whats-new.plist` off the main actor.
    nonisolated static func bundledWhatsNew() async -> AppWhatsNew {
        let url = Bundle.module.url(forResource: "whats-new.plist", withExtension: "")!

        let data = try! Data(contentsOf: url) // swiftlint:disable:this force_try
        let decoder = PropertyListDecoder()
        let appWhatsNew = try! decoder.decode(AppWhatsNew.self, from: data) // swiftlint:disable:this force_try

        return appWhatsNew
    }

    /// Presents the sync or app icon reveal when a version has one, otherwise the feature list.
    func present(
        _ versions: [WhatsNewVersion],
        from parent: UIViewController,
        onChooseAnotherIcon: (() -> Void)?
    ) {
        // A version with nothing for this person shows nothing and isn't counted; it is still marked as seen.
        let shownVersions = versions.filter(\.showsSomething)
        guard let latestVersion = versions.latestVersion, !shownVersions.isEmpty else {
            return
        }
        analytics.presentWhatsNew(versions: shownVersions.map(\.version))

        let items = versions.flatMap(\.items)
        // A reveal is counted under its own entry's version, so its numbers stay comparable when a newer
        // entry, such as a card, shows along with it. What is marked as seen is the newest entry shown.
        if let syncVersion = versions.filter({ $0.reveal == .sync }).latestVersion {
            presentSyncReveal(version: syncVersion, seenVersion: latestVersion, items: items, from: parent)
            return
        }
        if let appIconVersion = versions.filter({ $0.reveal == .appIcon }).latestVersion {
            presentAppIconReveal(
                version: appIconVersion,
                seenVersion: latestVersion,
                items: items,
                from: parent,
                onChooseAnotherIcon: onChooseAnotherIcon
            )
        } else if !items.isEmpty {
            presentFeatureList(items, version: latestVersion, from: parent)
        }
    }

    // MARK: Private

    private let analytics: AnalyticsLibrary
    private let launchVersion: LaunchVersionUpdate
    private let appIconCatalog: AppIconCatalog
    private let openHelp: @MainActor (HelpTopic, UIViewController) -> Void
    private let store = AppWhatsNewVersionStore()
    private let legacyImportPreferences = LegacyImportPreferences.shared

    /// The audiences this person is in, read when What's New decides.
    ///
    /// An update from 3.0 imports its data before the app's UI is built, so the import's findings are
    /// already recorded by then, on the first launch after the update too.
    private var audiences: Set<WhatsNewAudience> {
        var audiences: Set<WhatsNewAudience> = []
        if legacyImportPreferences.hadPageBookmarks || legacyImportPreferences.hadHighlights {
            audiences.insert(.hadBookmarksOrHighlightsIn3_0)
        }
        return audiences
    }

    /// Records `version` as seen. It never moves back, such as when an older reveal
    /// is dismissed after a signed-in user skipped the newer sync reveal.
    private func markSeen(_ version: String) {
        if let lastSeenVersion = store.lastSeenVersion,
           lastSeenVersion.compare(version, options: .numeric) == .orderedDescending
        {
            return
        }
        store.lastSeenVersion = version
    }

    private let authenticationClient: any AuthenticationClient

    /// Signed-in users skip the sync reveal; older versions still present.
    private func skippingSyncRevealIfSignedIn(_ versions: [WhatsNewVersion]) async -> [WhatsNewVersion] {
        guard let syncVersion = versions.filter({ $0.reveal == .sync }).latestVersion, await isSignedIn() else {
            return versions
        }
        logger.info("WhatsNew: signed in to Quran.com, skipping the sync reveal of \(syncVersion)")
        analytics.skipSyncReveal(version: syncVersion)
        store.lastSeenVersion = syncVersion
        return versions.filter { $0.reveal != .sync }
    }

    /// Whether the user is signed in, once MobileSync has read the stored session.
    ///
    /// At launch `authenticationState` reads signed out until the session is read, so this waits for the
    /// first signed-in user update, which comes once it is read, without a network refresh.
    private func isSignedIn() async -> Bool {
        do {
            for try await user in authenticationClient.loggedInUserUpdates {
                // A nil user can also be a signed-in session whose profile isn't known yet.
                return user != nil ? true : await authenticationClient.authenticationState == .authenticated
            }
        } catch {
            logger.error("WhatsNew: failed to read the signed-in user: \(error)")
        }
        // The updates ended before the first one; the restore waits for the stored session.
        return await authenticationClient.safelyRestoreState() == .authenticated
    }

    private func presentAppIconReveal(
        version: String,
        seenVersion: String,
        items: [WhatsNewItem],
        from parent: UIViewController,
        onChooseAnotherIcon: (() -> Void)?
    ) {
        analytics.presentAppIconReveal(version: version)

        // Either action dismisses the reveal, so only the first tap counts,
        // even when both actions are tapped at once.
        var isDismissing = false
        let dismiss = { [weak self, weak parent] (action: AppIconRevealAction, completion: (() -> Void)?) in
            guard let self, !isDismissing else { return }
            isDismissing = true
            logger.info("WhatsNew: app icon reveal \(action.rawValue) tapped")
            analytics.appIconReveal(action, version: version)
            markSeen(seenVersion)
            parent?.dismiss(animated: true, completion: completion)
        }

        let viewController = AppIconRevealViewController(
            newIcon: appIconCatalog.defaultOption.previewImage,
            onContinue: { [weak self, weak parent] in
                dismiss(.continue) { [weak self, weak parent] in
                    // Older unseen versions keep their feature list.
                    guard let self, let parent, !items.isEmpty else { return }
                    presentFeatureList(items, version: seenVersion, from: parent)
                }
            },
            onChooseAnotherIcon: onChooseAnotherIcon.map { chooseAnotherIcon in
                { dismiss(.chooseAnotherIcon, chooseAnotherIcon) }
            },
            onReplay: { [weak self] in
                logger.info("WhatsNew: app icon reveal replayed")
                self?.analytics.replayAppIconReveal(version: version)
            }
        )
        parent.present(viewController, animated: true)
    }

    /// The sync reveal replaces older reveals; "Not now" still shows older feature items.
    private func presentSyncReveal(version: String, seenVersion: String, items: [WhatsNewItem], from parent: UIViewController) {
        analytics.presentSyncReveal(version: version)

        // Either action dismisses the reveal, so only the first tap counts.
        var isDismissing = false
        let dismiss = { [weak self, weak parent] (action: SyncRevealAction, completion: @escaping (UIViewController) -> Void) in
            guard let self, !isDismissing else { return }
            isDismissing = true
            logger.info("WhatsNew: sync reveal \(action.rawValue) tapped")
            analytics.syncReveal(action, version: version)
            store.lastSeenVersion = seenVersion
            parent?.dismiss(animated: true) { [weak parent] in
                guard let parent else { return }
                completion(parent)
            }
        }

        let viewController = SyncRevealViewController(
            onSignIn: { [weak self] in
                dismiss(.signIn) { parent in
                    self?.signIn(from: parent)
                }
            },
            onNotNow: { [weak self] in
                dismiss(.notNow) { parent in
                    // Older unseen versions keep their feature list.
                    guard !items.isEmpty else { return }
                    self?.presentFeatureList(items, version: seenVersion, from: parent)
                }
            }
        )
        parent.present(viewController, animated: true)
    }

    /// Starts the Quran.com sign-in once the reveal is gone.
    private func signIn(from viewController: UIViewController) {
        Task { [authenticationClient, analytics] in
            do {
                try await QuranSyncSignIn.signIn(
                    on: viewController,
                    authenticationClient: authenticationClient,
                    analytics: analytics,
                    source: .whatsNew
                )
            } catch {
                viewController.showErrorAlert(error: error)
            }
        }
    }

    private func presentFeatureList(_ items: [WhatsNewItem], version: String, from parent: UIViewController) {
        let navigationController = UINavigationController()
        let view = AppWhatsNewView(
            items: items,
            // Help opens over the list, so closing it comes back to what's new.
            openHelp: { [openHelp, weak navigationController] topic in
                guard let navigationController else { return }
                logger.info("WhatsNew: learn more about \(topic.rawValue)")
                openHelp(topic, navigationController)
            },
            onContinue: { [weak navigationController] in
                navigationController?.dismiss(animated: true)
                logger.info("WhatsNew continue button tapped")
            }
        )
        let viewController = AppWhatsNewViewController(rootView: view)
        markSeen(version)

        navigationController.setViewControllers([viewController], animated: false)
        navigationController.modalPresentationStyle = .pageSheet
        navigationController.isModalInPresentation = true
        navigationController.sheetPresentationController?.detents = [.large()]

        parent.present(navigationController, animated: true)
    }
}

private enum AppIconRevealAction: String {
    case `continue`
    case chooseAnotherIcon = "choose another icon"
}

private enum SyncRevealAction: String {
    case signIn = "sign in"
    case notNow = "not now"
}

private extension AnalyticsLibrary {
    func presentWhatsNew(versions: [String]) {
        logEvent("PresentingWhatsNew", value: versions.joined(separator: ","))
    }

    func presentAppIconReveal(version: String) {
        logEvent("PresentingAppIconReveal", value: version)
    }

    func replayAppIconReveal(version: String) {
        logEvent("AppIconRevealReplay", value: version)
    }

    func appIconReveal(_ action: AppIconRevealAction, version: String) {
        switch action {
        case .continue:
            logEvent("AppIconRevealContinue", value: version)
        case .chooseAnotherIcon:
            logEvent("AppIconRevealChooseAnotherIcon", value: version)
        }
    }

    func presentSyncReveal(version: String) {
        logEvent("PresentingSyncReveal", value: version)
    }

    func skipSyncReveal(version: String) {
        logEvent("SyncRevealSkippedSignedIn", value: version)
    }

    func syncReveal(_ action: SyncRevealAction, version: String) {
        switch action {
        case .signIn:
            logEvent("SyncRevealSignIn", value: version)
        case .notNow:
            logEvent("SyncRevealNotNow", value: version)
        }
    }
}
