//
//  AppWhatsNew.swift
//  Quran
//
//  Created by Afifi, Mohamed on 10/25/20.
//  Copyright © 2020 Quran.com. All rights reserved.
//

import HelpFeature
import Localization
import NoorUI

struct AppWhatsNew: Decodable {
    let versions: [WhatsNewVersion]
}

struct WhatsNewVersion: Decodable {
    let version: String
    let items: [WhatsNewItem]
    /// A full-screen reveal, presented before any feature items.
    let reveal: WhatsNewReveal?

    /// Whether the entry has a reveal or a card to show.
    var showsSomething: Bool {
        reveal != nil || !items.isEmpty
    }

    /// The entry with only the cards for a person in `audiences`. A card without an audience is for everyone.
    func keepingItems(for audiences: Set<WhatsNewAudience>) -> WhatsNewVersion {
        let items = items.filter { item in
            item.audience.map(audiences.contains) ?? true
        }
        return WhatsNewVersion(version: version, items: items, reveal: reveal)
    }
}

enum WhatsNewReveal: String, Decodable {
    /// The "Nightfall" reveal of the new app icon.
    case appIcon = "app-icon"
    /// Sync moving from iCloud to Quran.com.
    case sync
}

/// Who a card is for.
enum WhatsNewAudience: String, Decodable {
    /// People who used the app before 3.1.
    ///
    /// A last seen What's New version older than 3.1 says so for certain. A person already at 3.1 may have
    /// installed it fresh, so for them the only sign is page bookmarks or highlights brought over from 3.0.
    case usedTheAppBefore3_1 = "used-the-app-before-3.1"

    // MARK: Internal

    /// The audiences of a person who isn't on a fresh install.
    /// - Parameters:
    ///   - lastSeenVersion: The last What's New version the person saw, or nil when they update from a
    ///     version that predates What's New.
    ///   - hadBookmarksOrHighlightsIn3_0: Whether page bookmarks or highlights from 3.0 were brought
    ///     over on this device.
    static func audiences(lastSeenVersion: String?, hadBookmarksOrHighlightsIn3_0: Bool) -> Set<WhatsNewAudience> {
        let sawOnlyVersionsBefore3_1 = lastSeenVersion.map { lastSeenVersion in
            lastSeenVersion.compare(firstVersionOf3_1, options: .numeric) == .orderedAscending
        } ?? true
        return sawOnlyVersionsBefore3_1 || hadBookmarksOrHighlightsIn3_0 ? [.usedTheAppBefore3_1] : []
    }

    // MARK: Private

    /// The lowest What's New version a person on 3.1 has seen: a fresh install of 3.1 starts at it, and
    /// an update reaches it with the sync reveal. It stays put when the sync reveal's entry is bumped.
    private static let firstVersionOf3_1 = "3.1"
}

struct WhatsNewItem: Decodable {
    // MARK: Lifecycle

    init(
        title: String,
        subtitle: String,
        image: String,
        tags: [WhatsNewTag]?,
        help: String? = nil,
        audience: WhatsNewAudience? = nil
    ) {
        self.title = title
        self.subtitle = subtitle
        self.image = image
        self.tags = tags
        self.help = help
        self.audience = audience
    }

    // MARK: Internal

    let title: String
    let subtitle: String
    let image: String
    let tags: [WhatsNewTag]?
    /// The id of the help page with the rest of the story, such as `bookmarks-in-3-1`. The card then ends
    /// with a Learn More button.
    let help: String?
    /// Who the card is for, such as `used-the-app-before-3.1`. Everyone else never sees it.
    /// A card without one is for everyone.
    let audience: WhatsNewAudience?

    /// The help page the card's Learn More button opens.
    var helpTopic: HelpTopic? {
        help.flatMap(HelpTopic.init(rawValue:))
    }

    var localizedTitle: String {
        l(title)
    }

    var localizedDetails: [String] {
        subtitleText
            .components(separatedBy: .newlines)
            .map { detail in
                detail.hasPrefix("* ") ? String(detail.dropFirst(2)) : detail
            }
            .filter { !$0.isEmpty }
    }

    var localizedTags: [NoorTag] {
        tags?.map(\.localizedTag) ?? []
    }

    // MARK: Private

    // Use %%{table}:{key}%% to use a different localization within (e.g. %%Readers:qari_muaiqly_haramain_gapless%%)
    private var subtitleText: String {
        let text = l(subtitle)
        return text.replacingOccurrences(matchingPattern: "\\%\\%(.+?)\\%\\%") { substring in
            localizeText(substring)
        }
    }

    private func localizeText(_ text: String) -> String {
        let components = text.replacingOccurrences(of: "%%", with: "")
            .components(separatedBy: ":")
        return l(components[1], table: Table(rawValue: components[0])!)
    }
}

struct WhatsNewTag: Decodable {
    let title: String
    let tone: NoorTag.Tone

    var localizedTag: NoorTag {
        NoorTag(title: l(title), tone: tone)
    }
}
