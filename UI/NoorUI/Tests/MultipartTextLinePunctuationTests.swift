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

    func test_punctuationAfterHighlightedText_keepsItsOwnPart() {
        let highlighted: MultipartText = "\("Page 42", highlighting: [])"
        let text = MultipartText.format("%1$@, %2$@", arguments: [highlighted, .text("Juz' 3")])
        let parts = nonEmpty(WrappingPart.keepingPunctuationWithPreviousPart(text.parts))

        XCTAssertEqual(parts.map { $0.part.rawValue(locale: english) }, ["Page 42", ", ", "Juz' 3"])
        XCTAssertEqual(parts.map(\.trailingPunctuation), [nil, nil, nil])
    }

    // MARK: Layout

    /// "Al-Baqarah" fits the line but "Al-Baqarah, " doesn't. The comma used to start the second line.
    func test_view_atTheSuraNameWidth_neverStartsALineWithTheComma() async throws {
        guard #available(iOS 17.0, *) else { return }

        let rendered = try await MainActor.run {
            let width = EnglishLayout.fittingSize(Text("Al-Baqarah").font(.body), width: .greatestFiniteMagnitude, accessibility).width + 1
            let view = pageLocation.view(ofSize: .body, wrapsWideReferences: true)
            return try (width: width, ink: TextInk(rendering: EnglishLayout.pinned(view, accessibility), width: width))
        }

        XCTAssertLessThanOrEqual(rendered.ink.size.width, rendered.width)
        XCTAssertGreaterThan(rendered.ink.lines.count, 1)
        for (index, line) in rendered.ink.lines.enumerated() {
            XCTAssertFalse(line.startsWithPunctuation, "Line \(index + 1) starts with punctuation")
        }
        // The comma is drawn inside the reported size, at the end of a line.
        XCTAssertEqual(rendered.ink.lines.filter(\.endsWithComma).count, 1)
    }

    /// Normal text sizes keep the layout they had before: the punctuation is a part of its own.
    func test_view_atLargeSize_keepsThePunctuationAsItsOwnPart() async throws {
        guard #available(iOS 17.0, *) else { return }

        let rendered = try await MainActor.run {
            let width = EnglishLayout.fittingSize(Text("Al-Baqarah").font(.body), width: .greatestFiniteMagnitude).width + 1
            let view = pageLocation.view(ofSize: .body, wrapsWideReferences: true)
            return try TextInk(rendering: EnglishLayout.pinned(view), width: width)
        }

        XCTAssertEqual(rendered.lines.count, 2)
        XCTAssertEqual(rendered.lines.last?.startsWithPunctuation, true)
    }

    /// Chinese's full-width comma is about as wide as a letter pair, so the name it follows wraps sooner.
    func test_view_chineseComma_neverStartsALine() async throws {
        guard #available(iOS 17.0, *) else { return }

        let rendered = try await MainActor.run {
            let tail = EnglishLayout.fittingSize(chinese(Text("Baqarah，").font(.body)), width: .greatestFiniteMagnitude, accessibility)
            let width = tail.width + 2
            return try (width: width, ink: TextInk(rendering: EnglishLayout.pinned(chinese(chinesePageLocation), accessibility), width: width))
        }

        XCTAssertLessThanOrEqual(rendered.ink.size.width, rendered.width)
        XCTAssertGreaterThan(rendered.ink.lines.count, 1)
        for (index, line) in rendered.ink.lines.enumerated() {
            XCTAssertFalse(line.startsWithPunctuation, "Line \(index + 1) starts with punctuation")
        }
    }

    /// Too narrow for "Baqarah，", the name keeps its words whole, and the comma is a part of its own.
    func test_view_tooNarrowForTheLastWordAndComma_neverBreaksTheWord() async throws {
        guard #available(iOS 17.0, *) else { return }

        let rendered = try await MainActor.run {
            let word = try TextInk(rendering: EnglishLayout.pinned(chinese(Text("Baqarah").font(.body)), accessibility), width: .greatestFiniteMagnitude)
            let width = word.size.width + 2
            let text = try TextInk(rendering: EnglishLayout.pinned(chinese(chinesePageLocation), accessibility), width: width)
            return (word: word, width: width, text: text)
        }

        XCTAssertLessThanOrEqual(rendered.text.size.width, rendered.width)
        let wordBlobs = try XCTUnwrap(rendered.word.lines.first?.blobs.count)
        XCTAssertTrue(rendered.text.lines.contains { $0.blobs.count == wordBlobs }, "\"Baqarah\" isn't whole on a line")
    }

    /// The reference's size includes its punctuation.
    func test_punctuatedReference_sizeIncludesThePunctuation() async {
        guard #available(iOS 17.0, *) else { return }

        let widths = await MainActor.run {
            let reference = QuranReference.sura(Quran.hafsMadani1405.pages[41].startSura)
            return (
                punctuated: EnglishLayout.fittingSize(
                    QuranReferenceView(reference: reference, size: .body, trailingPunctuation: ", "),
                    width: .greatestFiniteMagnitude,
                    accessibility
                ).width,
                reference: EnglishLayout.fittingSize(
                    QuranReferenceView(reference: reference, size: .body),
                    width: .greatestFiniteMagnitude,
                    accessibility
                ).width,
                punctuation: EnglishLayout.fittingSize(Text(", ").font(.body), width: .greatestFiniteMagnitude, accessibility).width
            )
        }

        XCTAssertEqual(widths.punctuated, widths.reference + widths.punctuation, accuracy: 0.5)
    }

    /// A name too wide for the line wraps, and stays within it.
    func test_view_narrowerThanTheSuraName_wrapsTheName() async {
        guard #available(iOS 17.0, *) else { return }

        let sizes = await MainActor.run {
            let name = EnglishLayout.fittingSize(Text("Al-Baqarah").font(.body), width: .greatestFiniteMagnitude, accessibility)
            let width = name.width - 10
            let text = EnglishLayout.fittingSize(pageLocation.view(ofSize: .body, wrapsWideReferences: true), width: width, accessibility)
            return (width: width, line: name.height, text: text)
        }

        XCTAssertLessThanOrEqual(sizes.text.width, sizes.width)
        XCTAssertGreaterThan(sizes.text.height, 2.5 * sizes.line)
    }

    func test_view_thatFitsOneLine_keepsItsOneLineLayout() async {
        guard #available(iOS 17.0, *) else { return }

        let sizes = await MainActor.run {
            (
                EnglishLayout.fittingSize(pageLocation.view(ofSize: .body, wrapsWideReferences: true), width: 2000, accessibility),
                EnglishLayout.fittingSize(pageLocation.view(ofSize: .body, allowsWrapping: false), width: 2000, accessibility)
            )
        }

        XCTAssertEqual(sizes.0.width, sizes.1.width, accuracy: 0.5)
        XCTAssertEqual(sizes.0.height, sizes.1.height, accuracy: 0.5)
    }

    // MARK: Private

    private let english = EnglishLayout.locale
    private let accessibility = DynamicTypeSize.accessibility1

    /// Mirrors `"quran.page.location" = "%1$@, %2$@"`.
    private var pageLocation: MultipartText {
        let page = Quran.hafsMadani1405.pages[41]
        return MultipartText.format("%1$@, %2$@", arguments: ["\(sura: page.startSura)", .text("Page 42")])
    }

    /// Mirrors the Chinese `"quran.page.location" = "%1$@，%2$@"`.
    private var chinesePageLocation: some View {
        let page = Quran.hafsMadani1405.pages[41]
        return MultipartText.format("%1$@，%2$@", arguments: ["\(sura: page.startSura)", .text("第42页")])
            .view(ofSize: .body, wrapsWideReferences: true)
    }

    @available(iOS 17.0, *)
    private func chinese(_ content: some View) -> some View {
        content.typesettingLanguage(Locale.Language(identifier: "zh-Hans"))
    }

    /// Drops a format's empty parts, which take no room.
    private func nonEmpty(_ parts: [WrappingPart]) -> [WrappingPart] {
        parts.filter { !$0.part.rawValue(locale: english).isEmpty || $0.trailingPunctuation != nil }
    }

    private func split(_ text: String) -> (punctuation: String, rest: String)? {
        WrappingPart.splittingLeadingPunctuation(text)
    }
}
