//
//  AppWhatsNewPlan.swift
//
//
//  Created by Mohamed Afifi on 2026-09-29.
//

import AppMigrator
import Foundation

/// What What's New does after launch.
enum AppWhatsNewPlan {
    /// Nothing new since the last seen version.
    case none
    /// A fresh install starts with every version already seen.
    case markSeen(version: String)
    /// Present these unseen versions. Each has only the cards for this person, so one may have nothing to show.
    case present([WhatsNewVersion])

    // MARK: Lifecycle

    /// - Parameters:
    ///   - lastSeenVersion: The last version the user saw. The `-whats-new.seen-version 0`
    ///     launch argument overrides it, so a fresh install with the argument still presents.
    ///   - launchVersion: How this launch relates to the previous one, captured before
    ///     the launch commits the current app version.
    ///   - hadBookmarksOrHighlightsIn3_0: Whether page bookmarks or highlights from 3.0 were brought
    ///     over on this device. With `lastSeenVersion`, it decides the audiences this person is in;
    ///     a card for another audience is left out.
    init(
        whatsNew: AppWhatsNew,
        lastSeenVersion: String?,
        launchVersion: LaunchVersionUpdate,
        hadBookmarksOrHighlightsIn3_0: Bool
    ) {
        if case .firstLaunch = launchVersion, lastSeenVersion == nil {
            self = whatsNew.versions.latestVersion.map { .markSeen(version: $0) } ?? .none
            return
        }
        // A fresh install returned above. A first launch with the seen-version argument is not one, here too.
        let audiences = WhatsNewAudience.audiences(
            lastSeenVersion: lastSeenVersion,
            hadBookmarksOrHighlightsIn3_0: hadBookmarksOrHighlightsIn3_0
        )

        let unseenVersions = whatsNew.versions.filter { version in
            guard let lastSeenVersion else {
                return true
            }
            return version.version.compare(lastSeenVersion, options: .numeric) == .orderedDescending
        }
        self = unseenVersions.isEmpty ? .none : .present(unseenVersions.map { $0.keepingItems(for: audiences) })
    }
}

extension [WhatsNewVersion] {
    var latestVersion: String? {
        map(\.version).max { lhs, rhs in
            lhs.compare(rhs, options: .numeric) == .orderedAscending
        }
    }
}
