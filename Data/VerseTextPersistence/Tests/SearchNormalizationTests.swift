//
//  SearchNormalizationTests.swift
//
//
//  Created by Mohamed Afifi on 2026-12-06.
//

import XCTest
@testable import VerseTextPersistence

final class SearchNormalizationTests: XCTestCase {
    /// Indexes on devices hold these outputs, so changing any of them needs a new `SearchIndex.version`.
    func testOutputsMatchIndexVersion() {
        let outputs = [
            " \u{1E24}unayn,  İstanbul’s ΟΔΟΣ straße \u{FB01}nd ",
            "أُولَٰٓئِكَ كتـــاب \u{FDF2}",
            "believers[[i.e. those]] fo\no",
            "foo_bar",
        ].map { $0.searchNormalized() }

        XCTAssertEqual([SearchIndex.version: outputs], [
            1: ["hunayn istanbuls οδοσ strasse find", "أولئك كتاب الله", "believers ie those foo", "foobar"],
        ])
    }

    func testKeepsLikeWildcardInPatterns() {
        XCTAssertEqual("_لله".searchNormalized(keepingWildcards: true), "_لله")
    }
}
