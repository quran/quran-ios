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
        let inputs = [
            " \u{1E24}unayn,  İstanbul’s ΟΔΟΣ straße \u{FB01}nd ",
            "أُولَٰٓئِكَ كتـــاب \u{FDF2}",
            "believers[[i.e. those]] fo\no",
            "foo_bar Al-Lauh &quot;x&quot;",
        ]
        let outputs = inputs.map { input in
            let columns = input.searchIndexColumns()
            return [columns.normalized, columns.words]
        }

        XCTAssertEqual([SearchIndex.version: outputs], [
            2: [
                ["hunayn istanbuls οδοσ strasse find", "hunayn istanbul s οδοσ strasse find"],
                ["أولئك كتاب الله", "أولئك كتاب الله"],
                ["believers ie those foo", "believers i e those fo o"],
                ["foobar allauh x", "foo bar al lauh x"],
            ],
        ])
    }

    func testKeepsLikeWildcardInPatterns() {
        XCTAssertEqual("_لله".searchNormalized(keepingWildcards: true), "_لله")
    }
}
