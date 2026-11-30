//
//  MultipartTextLinePunctuationTests.swift
//

import QuranKit
import SwiftUI
import UIKit
import XCTest
@testable import NoorUI

final class MultipartTextLinePunctuationTests: XCTestCase {
    // MARK: Splitting

    func test_splitting_takesTheCommaAndTheSpaceAfterIt() {
        XCTAssertEqual(split(", Page 42")?.punctuation, ", ")
        XCTAssertEqual(split(", Page 42")?.rest, "Page 42")
        XCTAssertEqual(split(", ")?.punctuation, ", ")
        XCTAssertEqual(split(", ")?.rest, "")
    }

    func test_splitting_takesArabicPunctuationAndBidiIsolates() {
        // The isolate that opens the next argument stays with it.
        XCTAssertEqual(split("\u{2069}، \u{2068}الصفحة")?.punctuation, "\u{2069}، ")
        XCTAssertEqual(split("\u{2069}، \u{2068}الصفحة")?.rest, "\u{2068}الصفحة")
        XCTAssertEqual(split("؛ ")?.punctuation, "؛ ")
        XCTAssertEqual(split(") and")?.punctuation, ") ")
    }

    func test_splitting_leavesTextThatCanStartALine() {
        XCTAssertNil(split("Page 42"))
        XCTAssertNil(split(" · "))
        XCTAssertNil(split("(note)"))
        XCTAssertNil(split("\u{00A0}– "))
        XCTAssertNil(split(""))
    }

    // MARK: Grouping

    /// "Al-Baqarah, Page 42" wrapped as "Al-Baqarah" over ", Page 42".
    func test_pageLocation_keepsTheCommaWithTheSuraName() {
        let parts = nonEmpty(WrappingPart.keepingPunctuationWithPreviousPart(pageLocation.parts.flatMap(\.wrappingParts)))

        XCTAssertEqual(parts.map { $0.part.rawValue(locale: english) }, ["Al-Baqarah", "Page 42"])
        XCTAssertEqual(parts.map(\.trailingPunctuation), [", ", nil])
    }

    func test_punctuationInsideAPart_staysInIt() {
        let text: MultipartText = "Page 42, Juz' 3"
        let parts = WrappingPart.keepingPunctuationWithPreviousPart(text.parts)

        XCTAssertEqual(parts.map { $0.part.rawValue(locale: english) }, ["Page 42, Juz' 3"])
        XCTAssertEqual(parts.map(\.trailingPunctuation), [nil])
    }

    func test_leadingPunctuation_withNoPartBeforeIt_staysWhereItIs() {
        let text = MultipartText.format("%1$@", arguments: [.text(", Page 42")])
        let parts = nonEmpty(WrappingPart.keepingPunctuationWithPreviousPart(text.parts))

        XCTAssertEqual(parts.map { $0.part.rawValue(locale: english) }, [", Page 42"])
        XCTAssertEqual(parts.map(\.trailingPunctuation), [nil])
    }

    func test_punctuationAfterPlainText_joinsTheText() {
        let text = MultipartText.format("%1$@%2$@", arguments: [.text("Page 42"), .text(", Juz' 3")])
        let parts = nonEmpty(WrappingPart.keepingPunctuationWithPreviousPart(text.parts))

        XCTAssertEqual(parts.map { $0.part.rawValue(locale: english) }, ["Page 42, ", "Juz' 3"])
        XCTAssertEqual(parts.map(\.trailingPunctuation), [nil, nil])
    }

    // MARK: Layout

    /// The comma hangs past the line's end, instead of starting the next line or breaking the name at its hyphen.
    func test_view_atTheSuraNameWidth_keepsTheNameWholeOnItsLine() async {
        guard #available(iOS 17.0, *) else { return }

        let sizes = await MainActor.run {
            let name = fittingSize(Text("Al-Baqarah").font(.body), width: .greatestFiniteMagnitude)
            // Wide enough for the name alone, too narrow for its comma after it.
            let width = name.width + 1
            let text = fittingSize(pageLocation.view(ofSize: .body, wrapsWideReferences: true), width: width)
            return (width: width, line: name.height, text: text)
        }

        XCTAssertLessThanOrEqual(sizes.text.width, sizes.width)
        // The name, then "Page 42".
        XCTAssertEqual(sizes.text.height, 2 * sizes.line, accuracy: sizes.line / 2)
    }

    /// A name too wide for the line wraps, and stays within it.
    func test_view_narrowerThanTheSuraName_wrapsTheName() async {
        guard #available(iOS 17.0, *) else { return }

        let sizes = await MainActor.run {
            let name = fittingSize(Text("Al-Baqarah").font(.body), width: .greatestFiniteMagnitude)
            let width = name.width - 10
            let text = fittingSize(pageLocation.view(ofSize: .body, wrapsWideReferences: true), width: width)
            return (width: width, line: name.height, text: text)
        }

        XCTAssertLessThanOrEqual(sizes.text.width, sizes.width)
        XCTAssertGreaterThan(sizes.text.height, 2.5 * sizes.line)
    }

    func test_view_thatFitsOneLine_keepsItsOneLineLayout() async {
        guard #available(iOS 17.0, *) else { return }

        let sizes = await MainActor.run {
            (
                fittingSize(pageLocation.view(ofSize: .body, wrapsWideReferences: true), width: 1000),
                fittingSize(pageLocation.view(ofSize: .body, allowsWrapping: false), width: 1000)
            )
        }

        XCTAssertEqual(sizes.0.width, sizes.1.width, accuracy: 0.5)
        XCTAssertEqual(sizes.0.height, sizes.1.height, accuracy: 0.5)
    }

    // MARK: Private

    private let english = Locale(identifier: "en-CA")

    /// Mirrors `"quran.page.location" = "%1$@, %2$@"`.
    private var pageLocation: MultipartText {
        let page = Quran.hafsMadani1405.pages[41]
        return MultipartText.format("%1$@, %2$@", arguments: ["\(sura: page.startSura)", .text("Page 42")])
    }

    /// Drops a format's empty parts, which take no room.
    private func nonEmpty(_ parts: [WrappingPart]) -> [WrappingPart] {
        parts.filter { !$0.part.rawValue(locale: english).isEmpty || $0.trailingPunctuation != nil }
    }

    private func split(_ text: String) -> (punctuation: String, rest: String)? {
        WrappingPart.splittingLeadingPunctuation(text)
    }

    @available(iOS 17.0, *)
    @MainActor
    private func fittingSize(_ content: some View, width: CGFloat) -> CGSize {
        let pinned = content
            .environment(\.locale, english)
            .dynamicTypeSize(.large)
            .typesettingLanguage(Locale.Language(identifier: "en"))
        return UIHostingController(rootView: pinned)
            .sizeThatFits(in: CGSize(width: width, height: .greatestFiniteMagnitude))
    }
}
