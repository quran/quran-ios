//
//  ContentTranslationReaderPositionTests.swift
//
//
//  Created by Mohamed Afifi on 2026-11-28.
//

import AnnotationsService
import QuranKit
import QuranText
import SwiftUI
import XCTest
@testable import QuranTranslationFeature
@testable import UIx

@MainActor
final class ContentTranslationReaderPositionTests: XCTestCase {
    override func setUp() {
        super.setUp()
        // The package test runner has no window scene to drive scroll animations.
        animationsWereEnabled = UIView.areAnimationsEnabled
        UIView.setAnimationsEnabled(false)
    }

    override func tearDown() {
        UIView.setAnimationsEnabled(animationsWereEnabled)
        super.tearDown()
    }

    // MARK: Restoring

    func testPageRebuiltInLandscapeScrollsBackToTheReaderRow() async throws {
        try await assertRebuiltPageScrollsBackToTheReaderRow(from: portrait, to: landscape)
    }

    func testPageRebuiltInPortraitScrollsBackToTheReaderRow() async throws {
        try await assertRebuiltPageScrollsBackToTheReaderRow(from: landscape, to: portrait)
    }

    func testContentLoadedAfterThePageAppearsScrollsBackToTheReaderRow() async throws {
        let positions = TranslationReaderPositions()
        let row = TranslationItemId.verseNumber(pageVerses[4])
        positions.setItem(row, on: page)
        // Like a rebuilt page, whose content loads once its view's task runs.
        let viewModel = makeContentTranslationViewModel(readerPositions: positions)
        viewModel.verses = pageVerses
        let list = try await hostTranslationList(viewModel, size: landscape)
        defer { list.window.isHidden = true }
        XCTAssertNil(topItem(of: list))

        commitContent(to: viewModel)

        await waitUntilTopItem(of: list, is: row)
        XCTAssertNil(viewModel.readerItemToRestore)
    }

    func testRestoreKeepsTheReaderRowInsideALongVerse() async throws {
        let positions = TranslationReaderPositions()
        // A verse shown in several translations spans many rows; the reader was at its last translation.
        let row = TranslationItemId.translationTextChunk(pageVerses[2], translationId: 3, chunkIndex: 0)
        positions.setItem(row, on: page)

        let list = try await hostTranslationList(makeViewModel(positions: positions, translationCount: 3), size: landscape)
        defer { list.window.isHidden = true }

        await waitUntilTopItem(of: list, is: row)
    }

    func testRestoreFallsBackToTheVerseWhenItsRowIsGone() {
        let positions = TranslationReaderPositions()
        // Such as a row of a translation that's no longer selected.
        positions.setItem(.translationTextChunk(pageVerses[3], translationId: 9, chunkIndex: 0), on: page)

        let viewModel = makeViewModel(positions: positions)

        XCTAssertEqual(viewModel.readerItemToRestore, .verseNumber(pageVerses[3]))
    }

    func testDragBeforeTheRestoreRunsKeepsTheReaderWhereTheyAre() async throws {
        let positions = TranslationReaderPositions()
        positions.setItem(.verseNumber(pageVerses[4]), on: page)
        let viewModel = makeContentTranslationViewModel(readerPositions: positions)
        viewModel.verses = pageVerses
        let list = try await hostTranslationList(viewModel, size: landscape)
        defer { list.window.isHidden = true }

        commitContent(to: viewModel)
        // Render the restore target, which schedules its scroll for a later turn.
        list.window.layoutIfNeeded()
        readerStartsDragging(list)
        try await Task.sleep(nanoseconds: 500_000_000)

        XCTAssertNil(viewModel.readerItemToRestore)
        XCTAssertEqual(list.scrollView.contentOffset.y, -list.scrollView.adjustedContentInset.top, accuracy: 1)
    }

    func testRestoredRowStaysSavedAfterTheRestoreSettles() async throws {
        let positions = TranslationReaderPositions()
        let row = TranslationItemId.verseNumber(pageVerses[4])
        positions.setItem(row, on: page)
        let list = try await hostTranslationList(makeViewModel(positions: positions), size: landscape)
        defer { list.window.isHidden = true }
        await waitUntilTopItem(of: list, is: row)

        await waitForScrollToSettle()

        XCTAssertEqual(positions.item(on: page), row)
    }

    func testRestoredRowThatCannotReachTheTopStaysSavedUntilTheReaderDrags() async throws {
        let positions = TranslationReaderPositions()
        // The page's last verse; the list ends before it can scroll to the top.
        let row = TranslationItemId.verseNumber(try XCTUnwrap(pageVerses.last))
        positions.setItem(row, on: page)
        let list = try await hostTranslationList(makeViewModel(positions: positions), size: landscape)
        defer { list.window.isHidden = true }
        let scrollView = list.scrollView
        await waitUntil("Restores to the end: offset=\(scrollView.contentOffset)") {
            list.viewModel.readerItemToRestore == nil && scrollView.contentOffset.y > 0
        }
        XCTAssertNotEqual(topItem(of: list), row)

        await waitForScrollToSettle()
        XCTAssertEqual(positions.item(on: page), row)

        readerStartsDragging(list)
        scrollView.setContentOffset(CGPoint(x: 0, y: scrollView.contentOffset.y - 300), animated: false)
        await waitUntil("Saved: \(String(describing: positions.item(on: page)))") { [page] in
            positions.item(on: page) != row && positions.item(on: page) == self.topItem(of: list)
        }
    }

    // MARK: Recording

    func testScrollWithoutADragRecordsTheRowItSettlesOn() async throws {
        let positions = TranslationReaderPositions()
        let list = try await hostTranslationList(makeViewModel(positions: positions), size: portrait)
        defer { list.window.isHidden = true }
        _ = try await readerScrolls(list, positions: positions)

        // Such as a status-bar tap, which scrolls without the pan gesture.
        list.scrollView.setContentOffset(CGPoint(x: 0, y: -list.scrollView.adjustedContentInset.top), animated: false)

        // The page header has no row to return to: the reader is back at the top.
        await waitUntil("Saved: \(String(describing: positions.item(on: page)))") { [page] in
            positions.item(on: page) == nil
        }
    }

    func testSettlingWithoutLaidOutRowsKeepsTheReaderRow() {
        let positions = TranslationReaderPositions()
        let viewModel = makeViewModel(positions: positions)
        let row = TranslationItemId.verseNumber(pageVerses[4])
        positions.setItem(row, on: page)
        viewModel.onAppear()

        // The list isn't in a window, so nothing can be measured.
        viewModel.onScrollSettled()

        XCTAssertEqual(positions.item(on: page), row)
    }

    func testSettlingOnAPageThatDisappearedKeepsTheReaderRow() async throws {
        let positions = TranslationReaderPositions()
        let list = try await hostTranslationList(makeViewModel(positions: positions), size: portrait)
        defer { list.window.isHidden = true }
        let row = try await readerScrolls(list, positions: positions)

        list.viewModel.onDisappear()
        list.scrollView.setContentOffset(CGPoint(x: 0, y: -list.scrollView.adjustedContentInset.top), animated: false)
        list.viewModel.onScrollSettled()

        XCTAssertEqual(positions.item(on: page), row)
    }

    // MARK: Forgetting

    func testLeavingThePageForgetsTheReaderRow() {
        let positions = TranslationReaderPositions()
        positions.setItem(.verseNumber(pageVerses[2]), on: page)

        positions.visiblePagesChanged(to: [page, page.next!])
        XCTAssertEqual(positions.item(on: page), .verseNumber(pageVerses[2]))

        positions.visiblePagesChanged(to: [page.next!])
        XCTAssertNil(positions.item(on: page))

        let viewModel = makeViewModel(positions: positions)
        XCTAssertNil(viewModel.readerItemToRestore)
    }

    func testLateSettleOnAPageTheReaderLeftSavesNothing() {
        let positions = TranslationReaderPositions()
        positions.visiblePagesChanged(to: [page.next!])

        positions.setItem(.verseNumber(pageVerses[2]), on: page)

        XCTAssertNil(positions.item(on: page))
    }

    // MARK: Reloading in place

    func testNewFontSizeKeepsTheReaderRowForTheRebuiltPage() {
        let positions = TranslationReaderPositions()
        let viewModel = makeViewModel(positions: positions)
        let row = TranslationItemId.verseNumber(pageVerses[2])
        positions.setItem(row, on: page)

        // The list reloads in place and keeps its offset.
        viewModel.translationFontSize = viewModel.translationFontSize == .large ? .medium : .large

        XCTAssertEqual(positions.item(on: page), row)
        XCTAssertEqual(makeViewModel(positions: positions).readerItemToRestore, row)
    }

    func testNewTranslationSelectionKeepsTheReaderRowForTheRebuiltPage() {
        let positions = TranslationReaderPositions()
        let viewModel = makeViewModel(positions: positions, translationCount: 3)
        let row = TranslationItemId.translationTextChunk(pageVerses[2], translationId: 3, chunkIndex: 0)
        positions.setItem(row, on: page)

        viewModel.selectedTranslations = [1]

        XCTAssertEqual(positions.item(on: page), row)
        // The row's translation is gone from the rebuilt page, so it returns to the row's verse.
        XCTAssertEqual(makeViewModel(positions: positions).readerItemToRestore, .verseNumber(pageVerses[2]))
    }

    // MARK: Navigation

    func testRememberedNavigationGivesWayToTheReaderRowInRebuiltContent() async {
        let positions = TranslationReaderPositions()
        let row = TranslationItemId.verseNumber(pageVerses[2])
        positions.setItem(row, on: page)
        let service = VerseOverlayService()
        // Rebuilt content gets the navigation it scrolled to earlier, before the reader scrolled on to `row`.
        service.overlays.navigationTarget = pageVerses[5]

        let viewModel = makeViewModel(positions: positions, overlayService: service)
        viewModel.onAppear()
        await drainMainQueue()

        XCTAssertEqual(viewModel.readerItemToRestore, row)
        XCTAssertNil(viewModel.scrollToItem)
        XCTAssertNil(service.overlays.navigationTarget)
    }

    func testNavigationTakesOverFromTheReaderRow() async {
        let positions = TranslationReaderPositions()
        positions.setItem(.verseNumber(pageVerses[2]), on: page)
        let service = VerseOverlayService()
        let viewModel = makeViewModel(positions: positions, overlayService: service)
        viewModel.onAppear()
        await drainMainQueue()

        service.overlays.navigationTarget = pageVerses[5]
        await drainMainQueue()

        XCTAssertEqual(viewModel.scrollToItem?.ayah, pageVerses[5])
        XCTAssertNil(viewModel.readerItemToRestore)
        // Content rebuilt before the navigation's scroll settles follows the navigation, not the older row.
        XCTAssertNil(positions.item(on: page))
    }

    // MARK: Private

    private let portrait = CGSize(width: 375, height: 500)
    private let landscape = CGSize(width: 900, height: 500)
    private var animationsWereEnabled = true
    private let page = Quran.hafsMadani1405.pages[2]
    private var pageVerses: [AyahNumber] { page.verses }

    /// Page 3's translation with long text, already loaded.
    private func makeViewModel(
        positions: TranslationReaderPositions,
        overlayService: VerseOverlayService = .init(),
        translationCount: Int = 1
    ) -> ContentTranslationViewModel {
        let viewModel = makeContentTranslationViewModel(overlayService: overlayService, readerPositions: positions)
        viewModel.verses = pageVerses
        commitContent(to: viewModel, translationCount: translationCount)
        return viewModel
    }

    private func commitContent(to viewModel: ContentTranslationViewModel, translationCount: Int = 1) {
        let longText = String(repeating: "A long translation line that wraps. ", count: 12)
        viewModel.commitLoadedContent(
            verses: pageVerses,
            translations: (1 ... translationCount).map { makeTranslation(id: $0) },
            verseTexts: Dictionary(uniqueKeysWithValues: pageVerses.map { verse in
                (verse, makeVerseText(translationCount: translationCount) { _ in longText })
            })
        )
    }

    /// Switching between single and side-by-side pages builds the page's content again at the new size.
    private func assertRebuiltPageScrollsBackToTheReaderRow(from oldSize: CGSize, to newSize: CGSize) async throws {
        let positions = TranslationReaderPositions()
        let oldList = try await hostTranslationList(makeViewModel(positions: positions), size: oldSize)
        let row = try await readerScrolls(oldList, positions: positions)
        oldList.window.isHidden = true

        let newList = try await hostTranslationList(makeViewModel(positions: positions), size: newSize)
        defer { newList.window.isHidden = true }

        await waitUntilTopItem(of: newList, is: row)
        XCTAssertNil(newList.viewModel.readerItemToRestore)
    }

    /// Scrolls the list mid-page, and returns the row recorded at the top once the scroll settles.
    private func readerScrolls(_ list: HostedTranslationList, positions: TranslationReaderPositions) async throws -> TranslationItemId {
        list.scrollView.setContentOffset(CGPoint(x: 0, y: 1200 - list.scrollView.adjustedContentInset.top), animated: false)
        list.window.layoutIfNeeded()

        await waitUntil("Saved: \(String(describing: positions.item(on: page))), top: \(String(describing: topItem(of: list)))") { [page] in
            positions.item(on: page) != nil && positions.item(on: page) == self.topItem(of: list)
        }
        let row = try XCTUnwrap(positions.item(on: page))
        XCTAssertGreaterThan(try XCTUnwrap(row.ayah), pageVerses[1])
        return row
    }

    private func topItem(of list: HostedTranslationList) -> TranslationItemId? {
        list.viewModel.tracker.itemsFromVisibleTop().first { !$0.isSeparator }
    }

    private func waitUntilTopItem(of list: HostedTranslationList, is item: TranslationItemId) async {
        await waitUntil("Top: \(String(describing: topItem(of: list))), expected \(item)") {
            self.topItem(of: list) == item
        }
    }
}
