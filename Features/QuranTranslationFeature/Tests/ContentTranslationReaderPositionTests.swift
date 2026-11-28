//
//  ContentTranslationReaderPositionTests.swift
//
//
//  Created by Mohamed Afifi on 2026-11-28.
//

import AnnotationsService
import QuranKit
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

    func testResizedListKeepsTheReaderVerse() async throws {
        let list = try hostList(positions: TranslationReaderPositions(), size: landscape)
        defer { list.window.isHidden = true }
        let verse = try readerScrolls(list)

        // Such as Split View narrowing the window without switching to single pages.
        resize(list.window, to: portrait)

        await waitUntilTopVerse(of: list, is: verse)
    }

    func testPageRebuiltInLandscapeScrollsBackToTheReaderVerse() async throws {
        try await assertRebuiltPageScrollsBackToTheReaderVerse(from: portrait, to: landscape)
    }

    func testPageRebuiltInPortraitScrollsBackToTheReaderVerse() async throws {
        try await assertRebuiltPageScrollsBackToTheReaderVerse(from: landscape, to: portrait)
    }

    func testLeavingThePageForgetsTheReaderVerse() {
        let positions = TranslationReaderPositions()
        positions.setVerse(pageVerses[2], on: page)

        positions.visiblePagesChanged(to: [page, page.next!])
        XCTAssertEqual(positions.verse(on: page), pageVerses[2])

        positions.visiblePagesChanged(to: [page.next!])
        XCTAssertNil(positions.verse(on: page))

        let viewModel = makeViewModel(positions: positions)
        XCTAssertNil(viewModel.readerVerseToRestore)
    }

    func testNavigationTakesOverFromTheReaderVerse() async {
        let positions = TranslationReaderPositions()
        positions.setVerse(pageVerses[2], on: page)
        let service = VerseOverlayService()
        service.overlays.navigationTarget = pageVerses[5]
        let viewModel = makeViewModel(positions: positions, overlayService: service)
        XCTAssertEqual(viewModel.readerVerseToRestore, pageVerses[2])

        viewModel.onAppear()
        await drainMainQueue()

        XCTAssertEqual(viewModel.scrollToItem?.ayah, pageVerses[5])
        XCTAssertNil(viewModel.readerVerseToRestore)
        XCTAssertNil(positions.verse(on: page))
    }

    // MARK: Private

    private struct HostedList {
        let window: UIWindow
        let scrollView: UIScrollView
        let viewModel: ContentTranslationViewModel
    }

    private let portrait = CGSize(width: 375, height: 500)
    private let landscape = CGSize(width: 900, height: 500)
    private var animationsWereEnabled = true
    private let page = Quran.hafsMadani1405.pages[2]
    private var pageVerses: [AyahNumber] { page.verses }

    /// Page 3's translation with long text, already loaded.
    private func makeViewModel(
        positions: TranslationReaderPositions,
        overlayService: VerseOverlayService = .init()
    ) -> ContentTranslationViewModel {
        let viewModel = makeContentTranslationViewModel(overlayService: overlayService, readerPositions: positions)
        let longText = String(repeating: "A long translation line that wraps. ", count: 12)
        viewModel.verses = pageVerses
        viewModel.commitLoadedContent(
            verses: pageVerses,
            translations: [makeTranslation(id: 1)],
            verseTexts: Dictionary(uniqueKeysWithValues: pageVerses.map { verse in
                (verse, makeVerseText(translationCount: 1) { _ in longText })
            })
        )
        return viewModel
    }

    /// Switching between single and side-by-side pages builds the page's content again at the new size.
    private func assertRebuiltPageScrollsBackToTheReaderVerse(from oldSize: CGSize, to newSize: CGSize) async throws {
        let positions = TranslationReaderPositions()
        let oldList = try hostList(positions: positions, size: oldSize)
        let verse = try readerScrolls(oldList)
        oldList.window.isHidden = true

        let newList = try hostList(positions: positions, size: newSize)
        defer { newList.window.isHidden = true }

        await waitUntilTopVerse(of: newList, is: verse)
        XCTAssertNil(newList.viewModel.readerVerseToRestore)
    }

    private func hostList(positions: TranslationReaderPositions, size: CGSize) throws -> HostedList {
        let viewModel = makeViewModel(positions: positions)
        #if QURAN_SYNC
        let view = ContentTranslationView(viewModel: viewModel, onAyahNumberTapped: nil)
        #else
        let view = ContentTranslationView(viewModel: viewModel)
        #endif
        let controller = UIHostingController(rootView: view.ignoresSafeArea())
        let window = UIWindow(frame: CGRect(origin: .zero, size: size))
        window.rootViewController = controller
        window.makeKeyAndVisible()
        window.layoutIfNeeded()
        let scrollView = try XCTUnwrap(window.findSubview(ofType: UICollectionView.self) ?? window.findSubview(ofType: UITableView.self))
        return HostedList(window: window, scrollView: scrollView, viewModel: viewModel)
    }

    /// Scrolls the list mid-page as the reader would, and returns the verse left at the top.
    private func readerScrolls(_ list: HostedList) throws -> AyahNumber {
        let observers = list.window.findSubviews(ofType: ScrollDragObserverView.self)
        let endObserver = try XCTUnwrap(observers.first { $0.endAction != nil })
        list.scrollView.setContentOffset(CGPoint(x: 0, y: 1200 - list.scrollView.adjustedContentInset.top), animated: false)
        list.window.layoutIfNeeded()

        // XCTest can't drive the list's pan gesture, so run what its settled scroll runs.
        try XCTUnwrap(endObserver.endAction)()

        let verse = try XCTUnwrap(list.viewModel.readerVerse)
        XCTAssertEqual(topVerse(of: list), verse)
        XCTAssertGreaterThan(verse, pageVerses[1])
        return verse
    }

    private func topVerse(of list: HostedList) -> AyahNumber? {
        list.viewModel.tracker.itemsFromVisibleTop { _ in true }
            .first { !$0.isSeparator }?
            .ayah
    }

    private func waitUntilTopVerse(of list: HostedList, is verse: AyahNumber) async {
        let expectation = XCTNSPredicateExpectation(
            predicate: NSPredicate { [self] _, _ in
                MainActor.assumeIsolated { topVerse(of: list) == verse }
            },
            object: nil
        )
        let result = await XCTWaiter.fulfillment(of: [expectation], timeout: 5)
        XCTAssertEqual(
            result,
            .completed,
            "Top verse: \(topVerse(of: list)?.nonLocalizedDescription ?? "none"), expected \(verse.nonLocalizedDescription)"
        )
    }

    private func resize(_ window: UIWindow, to size: CGSize) {
        window.frame = CGRect(origin: .zero, size: size)
        window.layoutIfNeeded()
    }
}
