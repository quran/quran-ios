import Foundation
import XCTest
@testable import Localization

final class LocalizationCatalogTests: XCTestCase {
    func testLocalizableStringsMatchEnglishCatalog() throws {
        let english = try strings(for: "en")

        for localization in supportedLocalizations where localization != "en" {
            let localized = try strings(for: localization)
            let englishKeys = Set(english.keys)
            let fallbackKeys = localization == "ar"
                ? englishOnlyFallbackKeys
                : englishFallbackKeys
            let expectedKeys = englishKeys.subtracting(fallbackKeys)
            XCTAssertEqual(
                Set(localized.keys),
                expectedKeys,
                "\(localization) Localizable.strings keys differ from English."
            )

            for key in english.keys where localized[key] != nil {
                XCTAssertEqual(
                    formatTokens(in: localized[key, default: ""]),
                    formatTokens(in: english[key, default: ""]),
                    "\(localization) has incompatible format placeholders for \(key)."
                )
            }
        }
    }

    func testLocalizableStringsdictMatchEnglishCatalog() throws {
        let english = try stringsdict(for: "en")

        for localization in supportedLocalizations where localization != "en" {
            XCTAssertEqual(
                Set(try stringsdict(for: localization).keys),
                Set(english.keys),
                "\(localization) Localizable.stringsdict keys differ from English."
            )
        }
    }

    func testLocalizableStringsdictPluralFormsMatchEnglishPlaceholders() throws {
        let english = try stringsdict(for: "en")

        for localization in supportedLocalizations where localization != "en" {
            for (key, value) in try stringsdict(for: localization) {
                let localizedEntry = try XCTUnwrap(value as? [String: Any], "\(localization) \(key)")
                let englishEntry = try XCTUnwrap(english[key] as? [String: Any], "en \(key)")
                for (variable, rules) in localizedEntry where variable != "NSStringLocalizedFormatKey" {
                    let localizedRules = try XCTUnwrap(rules as? [String: String], "\(localization) \(key) \(variable)")
                    let englishRules = try XCTUnwrap(
                        englishEntry[variable] as? [String: String],
                        "\(localization) \(key) has a plural variable English lacks: \(variable)."
                    )
                    let englishTokens = formatTokens(in: englishRules["other", default: ""])
                    for (category, form) in localizedRules where !category.hasPrefix("NSString") {
                        XCTAssertFalse(form.isEmpty, "\(localization) \(key) \(variable) \(category) is empty")
                        let tokens = formatTokens(in: form)
                        // Other forms may spell out the number, such as "One verse", but never add a placeholder.
                        if category == "other" {
                            XCTAssertEqual(tokens, englishTokens, "\(localization) \(key) \(variable) other: \(form)")
                        } else {
                            XCTAssertTrue(
                                Set(tokens).isSubset(of: englishTokens),
                                "\(localization) \(key) \(variable) \(category): \(form)"
                            )
                        }
                    }
                }
            }
        }
    }

    func testLocalizableStringsdictPluralsHaveEveryVariableAndOtherForm() throws {
        // iOS falls back to "other" for a count whose form is missing, so without it some counts show the wrong text.
        let variableExpression = try NSRegularExpression(pattern: #"%(?:\d+\$)?#@(\w+)@"#)
        for localization in supportedLocalizations {
            for (key, value) in try stringsdict(for: localization) {
                let entry = try XCTUnwrap(value as? [String: Any], "\(localization) \(key)")
                let format = try XCTUnwrap(entry["NSStringLocalizedFormatKey"] as? String, "\(localization) \(key)")
                let variables = variableExpression.matches(in: format, range: NSRange(format.startIndex..., in: format))
                    .compactMap { Range($0.range(at: 1), in: format).map { String(format[$0]) } }
                XCTAssertFalse(variables.isEmpty, "\(localization) \(key) names no plural variable: \(format)")
                for variable in variables {
                    let rules = try XCTUnwrap(entry[variable] as? [String: String], "\(localization) \(key) lacks \(variable)")
                    XCTAssertFalse(rules["other", default: ""].isEmpty, "\(localization) \(key) \(variable) has no other form")
                }
            }
        }
    }

    func testArabicReadingBookmarkDefaultsFollowTheNumberingSystem() {
        for (identifier, language, digits) in [
            ("ar_SA", "ar-SA", ["١", "٢", "٣"]),
            ("ar_MA", "ar-MA", ["1", "2", "3"]),
            ("ar_AE", "ar-AE", ["1", "2", "3"]),
            ("ar_SA@numbers=latn", "ar-SA", ["1", "2", "3"]),
        ] {
            let formatter = NumberFormatter()
            formatter.locale = Locale(identifier: identifier).fixedLocaleNumbers(systemLanguages: [language], appLanguages: [language])
            // Foundation can wrap %@ in directional isolates in a right-to-left format.
            let names = (1 ... 3).map {
                lFormat("bookmarks.reading.numbered-name", language: .arabic, formatter.format($0))
                    .replacingOccurrences(of: "\u{2068}", with: "")
                    .replacingOccurrences(of: "\u{2069}", with: "")
            }
            XCTAssertEqual(names, digits.map { "إشارة القراءة المرجعية \($0)" }, identifier)
        }
    }

    func testReferenceFormatsUseEachLocalizationsComma() throws {
        let commas = [
            "ar": "، ",
            "fa": "، ",
            "ug": "، ",
            "zh": "，",
        ]

        for localization in supportedLocalizations {
            let localized = try strings(for: localization)
            let comma = commas[localization, default: ", "]
            XCTAssertEqual(localized["list.separator.comma"], comma, "\(localization) list.separator.comma")
            // Translators may reorder the placeholders, so only check the comma is there.
            let referenceComma = comma.trimmingCharacters(in: .whitespaces)
            for key in ["quran.ayah.name", "quran.page.location"] {
                XCTAssertTrue(
                    localized[key, default: ""].contains(referenceComma),
                    "\(localization) \(key) is missing \(referenceComma)"
                )
            }
        }
    }

    func testReciterLanguageTitlesWrapTheLanguageInEachLocalizationsParentheses() throws {
        for localization in supportedLocalizations {
            let localized = try strings(for: localization)
            let parenthesized = localization == "zh" ? "（%@）" : "(%@)"
            XCTAssertTrue(
                localized["reciters.all-language", default: ""].contains(parenthesized),
                "\(localization) reciters.all-language is missing \(parenthesized)"
            )
        }
    }

    func testAudioDownloadSubtitleUsesTheMetadataSeparator() throws {
        for localization in supportedLocalizations {
            let localized = try strings(for: localization)
            // Translators may reorder the placeholders, so only check the separator is there.
            XCTAssertTrue(
                localized["audio.downloads.size-and-files", default: ""].contains(" · "),
                "\(localization) audio.downloads.size-and-files is missing \" · \""
            )
        }
    }

    func testChineseUsesFullWidthColonsAndParentheses() throws {
        // Chinese wraps the ayah number in 第…节.
        XCTAssertEqual(try strings(for: "zh")["quran.ayah.number"], "第%1$d节")
        // A colon between two numbers, such as an ayah coordinate "%d:%d", stays half-width.
        let numericColon = try NSRegularExpression(pattern: #"(\d|%(\d+\$)?[@d]):(?=\d|%)"#)
        for (key, value) in try strings(for: "zh") {
            let range = NSRange(value.startIndex..., in: value)
            let text = numericColon.stringByReplacingMatches(in: value, range: range, withTemplate: "$1")
            XCTAssertNil(
                text.rangeOfCharacter(from: CharacterSet(charactersIn: ":()")),
                "zh \(key) uses half-width punctuation: \(value)"
            )
        }
    }

    // MARK: - Private

    private let supportedLocalizations = [
        "ar",
        "de",
        "en",
        "es",
        "fa",
        "fr",
        "kk",
        "ms",
        "nl",
        "pt",
        "ru",
        "tr",
        "ug",
        "uz",
        "vi",
        "zh",
    ]

    private let englishFallbackKeys: Set<String> = [
        "quran.sura-name.indopak.17",
        "quran.sura-name.indopak.40",
        "quran.sura-name.indopak.41",
        "quran.sura-name.indopak.76",
        "quran.sura-name.indopak.111",
        "quran.sura-name-translation.indopak.17",
        "quran.sura-name-translation.indopak.40",
        "quran.sura-name-translation.indopak.41",
        "quran.sura-name-translation.indopak.76",
        "quran.sura-name-translation.indopak.111",
    ]

    private let englishOnlyFallbackKeys: Set<String> = [
        "quran.sura-name-translation.indopak.17",
        "quran.sura-name-translation.indopak.40",
        "quran.sura-name-translation.indopak.41",
        "quran.sura-name-translation.indopak.76",
        "quran.sura-name-translation.indopak.111",
    ]

    private func strings(for localization: String) throws -> [String: String] {
        try strings(named: "Localizable", for: localization)
    }

    private func stringsdict(for localization: String) throws -> [String: Any] {
        try stringsdict(named: "Localizable", for: localization)
    }

    private func strings(named table: String, for localization: String) throws -> [String: String] {
        try propertyList(named: "\(table).strings", for: localization)
    }

    private func stringsdict(named table: String, for localization: String) throws -> [String: Any] {
        try propertyList(named: "\(table).stringsdict", for: localization)
    }

    private func propertyList<Value>(
        named name: String,
        for localization: String
    ) throws -> [String: Value] {
        let bundleURL = try XCTUnwrap(
            Bundle.fixedModule.url(forResource: localization, withExtension: "lproj"),
            "Missing \(localization).lproj."
        )
        let bundle = try XCTUnwrap(Bundle(url: bundleURL))
        let components = name.split(separator: ".", maxSplits: 1).map(String.init)
        let resourceURL = try XCTUnwrap(
            bundle.url(forResource: components[0], withExtension: components[1]),
            "Missing \(name) for \(localization)."
        )
        let data = try Data(contentsOf: resourceURL)
        let propertyList = try PropertyListSerialization.propertyList(from: data, format: nil)
        return try XCTUnwrap(propertyList as? [String: Value])
    }

    private func formatTokens(in value: String) -> [String] {
        // Any conversion, so a translation can't add one English lacks.
        let formatExpression = try! NSRegularExpression(pattern: #"%(?:(\d+)\$)?((?:hh|h|ll|l|q|z|t|j)?[A-Za-z@])"#)
        let readerExpression = try! NSRegularExpression(pattern: #"%%Readers:[^%]+%%"#)
        let range = NSRange(value.startIndex..., in: value)
        let readerTokens = readerExpression.matches(in: value, range: range).compactMap { match in
            Range(match.range, in: value).map { String(value[$0]) }
        }
        let text = readerExpression.stringByReplacingMatches(in: value, range: range, withTemplate: "")
            .replacingOccurrences(of: "%%", with: "")

        // Number bare placeholders in order, so "%@ - %@" matches "%2$@ - %1$@",
        // but a dropped or repeated positional placeholder doesn't.
        var bareIndex = 0
        let formatTokens = formatExpression.matches(in: text, range: NSRange(text.startIndex..., in: text))
            .compactMap { match -> String? in
                guard let typeRange = Range(match.range(at: 2), in: text) else {
                    return nil
                }
                let index: String
                if let indexRange = Range(match.range(at: 1), in: text) {
                    index = String(text[indexRange])
                } else {
                    bareIndex += 1
                    index = String(bareIndex)
                }
                // %d, %i, %ld and %li all take an Int. Lokalise writes stringsdict counts as %li.
                let type = ["d", "i", "ld", "li"].contains(text[typeRange]) ? "d" : String(text[typeRange])
                return "%\(index)$\(type)"
            }
        return (formatTokens + readerTokens).sorted()
    }
}
