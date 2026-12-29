//
//  HelpAddress.swift
//

import FeaturesSupport
import Foundation
import NoorUI

/// Where a link on a help page leads.
enum HelpLink: Equatable {
    /// Another help page, which loads in place.
    case page
    /// A web page outside the help center, which opens in the in-app Safari sheet.
    case web(URL)
    /// Anything else, such as `mailto:` or an App Store link, which the system opens.
    case system(URL)
}

/// The addresses of the help pages: builds the one to open, and tells a help page from any other page.
struct HelpAddress: Equatable {
    // MARK: Lifecycle

    /// - Parameters:
    ///   - base: Where the help center is served, such as `https://ios.quran.app/help/`.
    ///   - languages: The languages the help center is written in.
    init(base: URL, languages: Set<String> = HelpAddress.languages) {
        // Topics are appended to the base, so it has to end with a slash.
        self.base = base.absoluteString.hasSuffix("/") ? base : base.appendingPathComponent("", isDirectory: true)
        self.languages = languages
    }

    // MARK: Internal

    /// The languages the help center is written in. English pages sit right under the base address, and every
    /// other language under its code, such as `ar/`. Add a language here once its pages are live.
    static let languages: Set<String> = [defaultLanguage, "ar"]
    static let defaultLanguage = "en"

    /// The app icons the help pages have colors for. They are the ids in `Help/content/themes.json`.
    static let iconIDs: Set<String> = ["navy-gold", "teal-white", "black-gold", "blue", "purple", "red", "orange", "green"]

    let base: URL
    let languages: Set<String>

    /// The address to open.
    /// - Parameters:
    ///   - topic: The page, or `nil` for the help center's home page.
    ///   - languageCode: The app's language, such as `ar`. A language the help center lacks gets English.
    ///   - iconID: The id of the app's Home Screen icon, which lends the pages its colors when they know it.
    ///   - appearance: Whether the app follows the device, or is set to light or dark.
    ///   - appDetails: The app version, device and iOS, which the pages pass on to the Contact Us form.
    func page(
        _ topic: HelpTopic?,
        languageCode: String?,
        iconID: String?,
        appearance: AppearanceMode,
        appDetails: AppSupportDetails
    ) -> URL {
        var url = base
        if let languageCode, languageCode != Self.defaultLanguage, languages.contains(languageCode) {
            url = url.appendingPathComponent(languageCode, isDirectory: true)
        }
        if let topic {
            url = url.appendingPathComponent(topic.rawValue, isDirectory: false)
        }
        var items: [URLQueryItem] = []
        if let iconID, Self.iconIDs.contains(iconID) {
            items.append(URLQueryItem(name: QueryName.icon, value: iconID))
        }
        items.append(URLQueryItem(name: QueryName.theme, value: Self.theme(for: appearance)))
        items.append(URLQueryItem(name: QueryName.app, value: appDetails.text))
        // The help screen has its own search bar, so the pages leave out their search fields.
        items.append(URLQueryItem(name: QueryName.search, value: "app"))

        guard var components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            return url
        }
        components.queryItems = items
        return components.url ?? url
    }

    /// The same page without what the app added to its address, for sharing with another person.
    func shareable(_ url: URL) -> URL {
        guard var components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            return url
        }
        let kept = components.queryItems?.filter { !QueryName.addedByTheApp.contains($0.name) } ?? []
        components.queryItems = kept.isEmpty ? nil : kept
        return components.url ?? url
    }

    /// Whether `url` is a page of the help center.
    func isHelpPage(_ url: URL) -> Bool {
        guard let scheme = url.scheme?.lowercased(), scheme == base.scheme?.lowercased(),
              url.host?.lowercased() == base.host?.lowercased(), url.port == base.port
        else {
            return false
        }
        // `URL.path` drops the slash at the end, which would let "/helpful" pass for a page under "/help/".
        let basePath = Self.path(of: base)
        let path = Self.path(of: url)
        // "/help" is the help center too: the host sends it to "/help/".
        return path.hasPrefix(basePath) || path + "/" == basePath
    }

    /// Where a link on a help page leads. Only help pages load in the help screen itself.
    func link(for url: URL) -> HelpLink {
        if isHelpPage(url) {
            return .page
        }
        switch url.scheme?.lowercased() {
        case "http", "https":
            return .web(url)
        default:
            return .system(url)
        }
    }

    // MARK: Private

    private enum QueryName {
        static let icon = "icon"
        static let theme = "theme"
        static let app = "app"
        static let search = "search"
        static let addedByTheApp: Set<String> = [icon, theme, app, search]
    }

    /// The path as written, with the slash at its end when it has one.
    private static func path(of url: URL) -> String {
        URLComponents(url: url, resolvingAgainstBaseURL: false)?.path ?? url.path
    }

    private static func theme(for appearance: AppearanceMode) -> String {
        switch appearance {
        case .light: "light"
        case .dark: "dark"
        case .auto: "auto"
        }
    }
}
