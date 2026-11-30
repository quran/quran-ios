//
//  QuranReferenceWrappingTests.swift
//

import NoorFont
import QuranKit
import SwiftUI
import UIKit
import XCTest
@testable import NoorUI

@MainActor
final class QuranReferenceWrappingTests: XCTestCase {
    override func setUp() async throws {
        try await super.setUp()
        if UIFont(name: "icomoon", size: 20) == nil {
            FontName.registerFonts()
        }
    }

    /// The Surahs list at the largest text size broke "Al-Fātihah" at its hyphen beside its Arabic name.
    func test_nameThatFitsOnlyAlone_keepsItsLineAndPutsTheArabicNameUnderIt() throws {
        guard #available(iOS 17.0, *) else { return }
        let sura = Quran.hafsMadani1405.suras[0]
        let name = QuranReference.sura(sura).rawValue(locale: EnglishLayout.locale)
        let nameText = Text(name).font(.body)
        let nameWidth = EnglishLayout.fittingSize(nameText, width: .greatestFiniteMagnitude, accessibility).width
        let reference: MultipartText = "\(sura: sura, nameStyle: .decorated)"
        // Wide enough for the name alone, too narrow for its Arabic name beside it.
        let width = nameWidth + 1

        let referenceInk = try TextInk(
            rendering: EnglishLayout.pinned(reference.view(ofSize: .body, wrapsWideReferences: true), accessibility),
            width: width
        )
        let nameInk = try TextInk(rendering: EnglishLayout.pinned(nameText, accessibility), width: .greatestFiniteMagnitude)

        XCTAssertLessThanOrEqual(referenceInk.size.width, width)
        let firstLine = try XCTUnwrap(referenceInk.lines.first)
        XCTAssertEqual(firstLine.blobs.count, nameInk.lines.first?.blobs.count, "The name isn't whole on its line")
        // The Arabic name's ink starts below the name's.
        XCTAssertTrue(referenceInk.lines.dropFirst().contains { $0.minY > firstLine.maxY })
    }

    /// Normal text sizes keep the layout they had before: the name wraps beside its Arabic name.
    func test_nameThatFitsOnlyAlone_atLargeSize_keepsTheArabicNameBesideIt() throws {
        guard #available(iOS 17.0, *) else { return }
        let sura = Quran.hafsMadani1405.suras[0]
        let nameText = Text(QuranReference.sura(sura).rawValue(locale: EnglishLayout.locale)).font(.body)
        let width = EnglishLayout.fittingSize(nameText, width: .greatestFiniteMagnitude).width + 1
        let reference: MultipartText = "\(sura: sura, nameStyle: .decorated)"

        let referenceInk = try TextInk(rendering: EnglishLayout.pinned(reference.view(ofSize: .body, wrapsWideReferences: true)), width: width)
        let nameInk = try TextInk(rendering: EnglishLayout.pinned(nameText), width: .greatestFiniteMagnitude)

        XCTAssertLessThanOrEqual(referenceInk.size.width, width)
        XCTAssertNotEqual(referenceInk.lines.first?.blobs.count, nameInk.lines.first?.blobs.count)
    }

    func test_referenceThatFits_keepsItsOneLineLayout() {
        guard #available(iOS 17.0, *) else { return }
        let reference: MultipartText = "\(sura: Quran.hafsMadani1405.suras[0], nameStyle: .decorated)"

        for size in [DynamicTypeSize.large, accessibility] {
            let wrapping = EnglishLayout.fittingSize(reference.view(ofSize: .body, wrapsWideReferences: true), width: 2000, size)
            let oneLine = EnglishLayout.fittingSize(reference.view(ofSize: .body, allowsWrapping: false), width: 2000, size)

            XCTAssertEqual(wrapping.width, oneLine.width, accuracy: 0.5, "\(size)")
            XCTAssertEqual(wrapping.height, oneLine.height, accuracy: 0.5, "\(size)")
        }
    }

    // MARK: Private

    private let accessibility = DynamicTypeSize.accessibility1
}
