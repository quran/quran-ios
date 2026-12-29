//
//  HelpAddressTests.swift
//

import FeaturesSupport
import NoorUI
import XCTest
@testable import HelpFeature

final class HelpAddressTests: XCTestCase {
    // MARK: Internal

    // MARK: - The page to open

    func test_page_withoutATopic_isTheHomePage() {
        XCTAssertEqual(path(of: page(nil)), "/help/")
    }

    func test_page_withATopic_endsWithItsID() {
        XCTAssertEqual(path(of: page(.readingBookmark)), "/help/reading-bookmark")
        XCTAssertEqual(path(of: page(.bookmarksIn3_1)), "/help/bookmarks-in-3-1")
    }

    func test_page_addsTheSlashABaseLacks() {
        let address = HelpAddress(base: URL(string: "https://help.example.com/help")!)

        XCTAssertEqual(address.base.absoluteString, "https://help.example.com/help/")
        XCTAssertEqual(path(of: page(.signIn, address: address)), "/help/sign-in")
    }

    func test_page_inArabic_sitsUnderAr() {
        XCTAssertEqual(HelpAddress.languages, ["en", "ar"])
        XCTAssertEqual(path(of: page(.signIn, languageCode: "ar")), "/help/ar/sign-in")
        XCTAssertEqual(path(of: page(nil, languageCode: "ar")), "/help/ar/")
    }

    func test_page_inALanguageWithoutHelpPages_isEnglish() {
        XCTAssertEqual(path(of: page(.signIn, languageCode: "fr")), "/help/sign-in")
        XCTAssertEqual(path(of: page(nil, languageCode: "ug")), "/help/")
    }

    func test_page_inALanguageTheHelpCenterHas_sitsUnderItsCode() {
        let address = HelpAddress(base: base, languages: ["en", "ar"])

        XCTAssertEqual(path(of: page(.signIn, languageCode: "ar", address: address)), "/help/ar/sign-in")
        XCTAssertEqual(path(of: page(nil, languageCode: "ar", address: address)), "/help/ar/")
        XCTAssertEqual(path(of: page(.signIn, languageCode: "en", address: address)), "/help/sign-in")
    }

    func test_page_inALanguageTheHelpCenterLacks_isEnglish() {
        let address = HelpAddress(base: base, languages: ["en", "ar"])

        XCTAssertEqual(path(of: page(.signIn, languageCode: "fr", address: address)), "/help/sign-in")
        XCTAssertEqual(path(of: page(.signIn, languageCode: nil, address: address)), "/help/sign-in")
    }

    func test_page_namesAnIconThePagesHaveColorsFor() {
        for iconID in ["navy-gold", "teal-white", "black-gold", "blue", "purple", "red", "orange", "green"] {
            XCTAssertEqual(query(of: page(nil, iconID: iconID))["icon"], iconID)
        }
    }

    func test_page_namesNoIconThePagesDoNotKnow() {
        XCTAssertNil(query(of: page(nil, iconID: "quran-engine"))["icon"])
        XCTAssertNil(query(of: page(nil, iconID: nil))["icon"])
    }

    func test_page_saysHowTheAppLooks() {
        XCTAssertEqual(query(of: page(nil, appearance: .auto))["theme"], "auto")
        XCTAssertEqual(query(of: page(nil, appearance: .light))["theme"], "light")
        XCTAssertEqual(query(of: page(nil, appearance: .dark))["theme"], "dark")
    }

    func test_page_carriesTheAppDetailsAsTheContactFormStoresThem() {
        let url = page(.contactUs)

        XCTAssertEqual(query(of: url)["app"], "3.1.4 (1)|iPhone18,3|27.2")
        XCTAssertEqual(query(of: url)["app"], details.text)
    }

    func test_page_saysTheAppHasItsOwnSearchBar() {
        XCTAssertEqual(query(of: page(nil))["search"], "app")
        XCTAssertEqual(query(of: page(.signIn, languageCode: "ar"))["search"], "app")
    }

    // MARK: - The address to share

    func test_shareable_dropsWhatTheAppAdded() {
        let url = page(.readingBookmark, iconID: "teal-white", appearance: .dark)

        XCTAssertEqual(address.shareable(url).absoluteString, "https://help.example.com/help/reading-bookmark")
    }

    func test_shareable_keepsWhatThePageAdded() {
        let url = URL(string: "https://help.example.com/help/?q=bookmark&icon=blue&theme=auto&app=x&search=app#sec-read")!

        XCTAssertEqual(address.shareable(url).absoluteString, "https://help.example.com/help/?q=bookmark#sec-read")
    }

    // MARK: - Where a link leads

    func test_link_toAHelpPage_staysInTheHelpScreen() {
        XCTAssertEqual(address.link(for: URL(string: "https://help.example.com/help/sign-in")!), .page)
        XCTAssertEqual(address.link(for: URL(string: "https://help.example.com/help/")!), .page)
        XCTAssertEqual(address.link(for: URL(string: "https://help.example.com/help")!), .page)
        XCTAssertEqual(address.link(for: URL(string: "https://HELP.example.com/help/img/sign-in-1.jpg")!), .page)
    }

    func test_link_toAnotherWebPage_opensOutsideTheHelpScreen() {
        for other in [
            "https://docs.google.com/forms/d/e/abc/viewform?entry.1=x",
            "https://quran.com/privacy",
            "https://help.example.com/helpful",
            "https://help.example.com/",
            "http://help.example.com/help/sign-in",
            "https://help.example.com:8443/help/sign-in",
            "https://example.com/help/sign-in",
        ] {
            let url = URL(string: other)!
            XCTAssertEqual(address.link(for: url), .web(url), other)
        }
    }

    func test_link_thatIsNotAWebPage_goesToTheSystem() {
        for other in ["mailto:someone@example.com", "itms-apps://itunes.apple.com/app/id1118663303", "tel:123"] {
            let url = URL(string: other)!
            XCTAssertEqual(address.link(for: url), .system(url), other)
        }
    }

    // MARK: Private

    private let base = URL(string: "https://help.example.com/help/")!
    private let details = AppSupportDetails(appVersion: "3.1.4 (1)", device: "iPhone18,3", systemVersion: "27.2")

    private var address: HelpAddress {
        HelpAddress(base: base)
    }

    private func page(
        _ topic: HelpTopic?,
        languageCode: String? = "en",
        iconID: String? = "navy-gold",
        appearance: AppearanceMode = .auto,
        address: HelpAddress? = nil
    ) -> URL {
        (address ?? self.address).page(
            topic,
            languageCode: languageCode,
            iconID: iconID,
            appearance: appearance,
            appDetails: details
        )
    }

    /// The path as written. `URL.path` would drop the slash at the end of the home page's.
    private func path(of url: URL) -> String {
        URLComponents(url: url, resolvingAgainstBaseURL: false)?.path ?? ""
    }

    private func query(of url: URL) -> [String: String] {
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        return Dictionary(uniqueKeysWithValues: items.map { ($0.name, $0.value ?? "") })
    }
}
