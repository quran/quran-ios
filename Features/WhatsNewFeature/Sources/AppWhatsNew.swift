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
}

enum WhatsNewReveal: String, Decodable {
    /// The "Nightfall" reveal of the new app icon.
    case appIcon = "app-icon"
    /// Sync moving from iCloud to Quran.com.
    case sync
}

struct WhatsNewItem: Decodable {
    // MARK: Lifecycle

    init(title: String, subtitle: String, image: String, tags: [WhatsNewTag]?, help: String? = nil) {
        self.title = title
        self.subtitle = subtitle
        self.image = image
        self.tags = tags
        self.help = help
    }

    // MARK: Internal

    let title: String
    let subtitle: String
    let image: String
    let tags: [WhatsNewTag]?
    /// The id of the help page with the rest of the story, such as `bookmarks-in-3-1`. The card then ends
    /// with a Learn More button.
    let help: String?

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
