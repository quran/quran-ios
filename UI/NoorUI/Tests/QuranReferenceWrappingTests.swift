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
        let name = QuranReference.sura(sura).rawValue(locale: english)
        let nameWidth = fittingSize(Text(name).font(.body), width: .greatestFiniteMagnitude).width
        let reference: MultipartText = "\(sura: sura, nameStyle: .decorated)"
        // Wide enough for the name alone, too narrow for its Arabic name beside it.
        let width = nameWidth + 1

        let referenceInk = try TextInk(rendering: pinned(reference.view(ofSize: .body, wrapsWideReferences: true)), width: width)
        let nameInk = try TextInk(rendering: pinned(Text(name).font(.body)), width: .greatestFiniteMagnitude)

        XCTAssertLessThanOrEqual(referenceInk.size.width, width)
        XCTAssertEqual(referenceInk.lines.count, 2)
        XCTAssertEqual(referenceInk.lines.first?.blobs.count, nameInk.lines.first?.blobs.count, "The name isn't whole")
    }

    func test_referenceThatFits_keepsItsOneLineLayout() {
        guard #available(iOS 17.0, *) else { return }
        let reference: MultipartText = "\(sura: Quran.hafsMadani1405.suras[0], nameStyle: .decorated)"

        let wrapping = fittingSize(reference.view(ofSize: .body, wrapsWideReferences: true), width: 1000)
        let oneLine = fittingSize(reference.view(ofSize: .body, allowsWrapping: false), width: 1000)

        XCTAssertEqual(wrapping.width, oneLine.width, accuracy: 0.5)
        XCTAssertEqual(wrapping.height, oneLine.height, accuracy: 0.5)
    }

    // MARK: Private

    private let english = Locale(identifier: "en-CA")

    @available(iOS 17.0, *)
    private func pinned(_ content: some View) -> some View {
        content
            .environment(\.locale, english)
            .dynamicTypeSize(.large)
            .typesettingLanguage(Locale.Language(identifier: "en"))
    }

    @available(iOS 17.0, *)
    private func fittingSize(_ content: some View, width: CGFloat) -> CGSize {
        UIHostingController(rootView: pinned(content))
            .sizeThatFits(in: CGSize(width: width, height: .greatestFiniteMagnitude))
    }
}
