import Foundation
import XCTest
@testable import Localization

/// The notes range and sync count labels take each language's plural forms.
final class CountPluralLocalizationTests: XCTestCase {
    func testNotesRangeUsesEnglishSingularAndPlural() throws {
        XCTAssertEqual(try format("notes.verses-count", 1, language: "en"), "(+1 ayah)")
        XCTAssertEqual(try format("notes.verses-count", 3, language: "en"), "(+3 ayat)")
    }

    func testNotesRangeUsesFrenchSingularAndPlural() throws {
        XCTAssertEqual(try format("notes.verses-count", 1, language: "fr"), "(+1 verset)")
        XCTAssertEqual(try format("notes.verses-count", 3, language: "fr"), "(+3 versets)")
    }

    func testNotesRangeUsesRussianPluralForms() throws {
        XCTAssertEqual(try format("notes.verses-count", 1, language: "ru"), "(+1 аят)")
        XCTAssertEqual(try format("notes.verses-count", 2, language: "ru"), "(+2 аята)")
        XCTAssertEqual(try format("notes.verses-count", 5, language: "ru"), "(+5 аятов)")
        XCTAssertEqual(try format("notes.verses-count", 21, language: "ru"), "(+21 аят)")
    }

    func testNotesRangeUsesArabicPluralFormsAndDigits() throws {
        let locale = Locale(identifier: "ar@numbers=arab")
        XCTAssertEqual(try format("notes.verses-count", 1, language: "ar", locale: locale), "(+آية واحدة)")
        XCTAssertEqual(try format("notes.verses-count", 2, language: "ar", locale: locale), "(+آيتان)")
        XCTAssertEqual(try format("notes.verses-count", 3, language: "ar", locale: locale), "(+٣ آيات)")
        XCTAssertEqual(try format("notes.verses-count", 11, language: "ar", locale: locale), "(+١١ آية)")
    }

    func testSyncCountsUseEnglishWording() throws {
        XCTAssertEqual(try format("sync.run.sent", 1, language: "en"), "Sent 1")
        XCTAssertEqual(try format("sync.run.received", 3, language: "en"), "Received 3")
        XCTAssertEqual(try format("sync.run.held", 1, language: "en"), "1 held back")
    }

    func testSyncCountsUseFrenchSingularAndPlural() throws {
        XCTAssertEqual(try format("sync.run.sent", 1, language: "fr"), "1 envoyé")
        XCTAssertEqual(try format("sync.run.sent", 3, language: "fr"), "3 envoyés")
        XCTAssertEqual(try format("sync.run.received", 1, language: "fr"), "1 reçu")
        XCTAssertEqual(try format("sync.run.received", 3, language: "fr"), "3 reçus")
        XCTAssertEqual(try format("sync.run.held", 1, language: "fr"), "1 retenu")
        XCTAssertEqual(try format("sync.run.held", 3, language: "fr"), "3 retenus")
    }

    func testEveryCountLabelResolvesInEveryLanguage() throws {
        let keys = ["notes.verses-count", "sync.run.sent", "sync.run.received", "sync.run.held"]
        for language in Bundle.fixedModule.localizations where language != "Base" {
            for key in keys {
                for count in [1, 2, 3, 5, 11, 21, 100] {
                    let text = try format(key, count, language: language)
                    XCTAssertFalse(text.contains("%"), "Unresolved plural in \(language) \(key): \(text)")
                    XCTAssertFalse(text.contains(key), "Missing \(language) \(key)")
                }
            }
        }
    }

    // MARK: - Private

    private func format(_ key: String, _ count: Int, language: String, locale: Locale? = nil) throws -> String {
        let url = try XCTUnwrap(Bundle.fixedModule.url(forResource: language, withExtension: "lproj"))
        let format = try XCTUnwrap(Bundle(url: url)).localizedString(forKey: key, value: nil, table: "Localizable")
        return String(format: format, locale: locale ?? Locale(identifier: language), arguments: [count])
    }
}
