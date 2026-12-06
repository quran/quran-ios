//
//  SearchNormalizationTests.swift
//
//
//  Created by Mohamed Afifi on 2026-12-06.
//

import GRDB
import XCTest
@testable import SQLitePersistence

final class SearchNormalizationTests: XCTestCase {
    func testFoldsLatinText() {
        XCTAssertEqual(" \u{1E24}unayn,  İstanbul’s ΟΔΟΣ straße \u{FB01}nd ".searchNormalized(), "hunayn istanbuls οδοσ strasse find")
    }

    func testFoldsArabicTextKeepingHamza() {
        XCTAssertEqual("أُولَٰٓئِكَ كتـــاب \u{FDF2}".searchNormalized(), "أولئك كتاب الله")
    }

    func testSeparatesFootnotesAndDropsControlCharacters() {
        XCTAssertEqual("believers[[i.e. those]] fo\no".searchNormalized(), "believers ie those foo")
    }

    func testKeepsLikeWildcardOnlyInPatterns() {
        XCTAssertEqual("foo_bar".searchNormalized(), "foobar")
        XCTAssertEqual("_لله".searchNormalized(keepingWildcards: true), "_لله")
    }

    func testFunctionIsAvailableOnConnections() async throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        let connection = DatabaseConnection(url: url, readonly: false)

        let values = try await connection.read { db in
            try Row.fetchOne(db, sql: "SELECT search_normalize('Ḥunayn,') AS text, search_normalize_pattern('_ا') AS pattern")
        }

        XCTAssertEqual(values?["text"], "hunayn")
        XCTAssertEqual(values?["pattern"], "_ا")
    }
}
