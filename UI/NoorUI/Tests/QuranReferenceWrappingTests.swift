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

    /// Normal text sizes wrap the name beside its Arabic name.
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

    func test_centeredReferenceTooWideForItsLine_centersItsCoordinate() throws {
        guard #available(iOS 17.0, *) else { return }
        let ayah = Quran.hafsMadani1405.suras[1].verses[24]
        let reference: MultipartText = "\(ayah: ayah)"

        let ink = try TextInk(
            rendering: EnglishLayout.pinned(
                reference.view(ofSize: .body, alignment: .center, wrapsWideReferences: true),
                .accessibility5
            ),
            width: 296
        )

        XCTAssertEqual(ink.lines.count, 2)
        let centers = ink.lines.compactMap { line in
            line.blobs.first.flatMap { first in line.blobs.last.map { Double(first.minX + $0.maxX) / 2 } }
        }
        // In pixels, at three per point. Letters' side bearings differ.
        XCTAssertEqual(centers[0], centers[1], accuracy: 12)
    }

    func test_rangeOverTwoSuras_wrapsReferencesTooWideForALine() {
        guard #available(iOS 17.0, *) else { return }
        let suras = Quran.hafsMadani1405.suras
        let range: MultipartText = "\(ayahRange: suras[62].verses[10] ... suras[63].verses[0])"

        let size = EnglishLayout.fittingSize(
            range.view(ofSize: .body, alignment: .center, wrapsWideReferences: true),
            width: 296,
            .accessibility5
        )

        XCTAssertLessThanOrEqual(size.width, 296)
    }

    // MARK: Private

    private let accessibility = DynamicTypeSize.accessibility1
}
