//
//  ContentTranslationTestFixtures.swift
//
//
//  Created by Mohamed Afifi on 2026-10-30.
//

import AnnotationsService
import Foundation
import QuranText
import QuranTextKit
import SwiftUI
import TranslationService
import XCTest
@testable import QuranTranslationFeature
@testable import UIx

/// A view model whose data services find no files, so tests commit content directly.
@MainActor
func makeContentTranslationViewModel(
    overlayService: VerseOverlayService = .init(),
    readerPositions: TranslationReaderPositions? = nil
) -> ContentTranslationViewModel {
    let unavailableURL = URL(fileURLWithPath: "/tmp/unavailable-quran-translation-test")
    return ContentTranslationViewModel(
        localTranslationsRetriever: .init(databasesURL: unavailableURL),
        dataService: .init(databasesURL: unavailableURL, quranFileURL: unavailableURL),
        overlayService: overlayService,
        readerPositions: readerPositions
    )
}

func makeTranslation(id: Translation.ID) -> Translation {
    Translation(
        id: id,
        displayName: "Translation \(id)",
        translator: nil,
        translatorForeign: nil,
        fileURL: URL(string: "https://example.com/translation-\(id).zip")!,
        fileName: "translation-\(id).db",
        languageCode: "en",
        version: 1
    )
}

func makeVerseText(translationCount: Int, text: (Int) -> String = { "Translation \($0)" }) -> VerseText {
    makeVerseText(translations: (0 ..< translationCount).map { index in
        TranslationString(text: text(index), quranRanges: [], footnoteRanges: [], footnotes: [])
    })
}

func makeVerseText(translations: [TranslationString]) -> VerseText {
    VerseText(arabicText: "Arabic", translations: translations.map { .string($0) }, arabicPrefix: [], arabicSuffix: [])
}

/// Runs the view model's scrolls, which it defers to the next main-queue turn.
func drainMainQueue() async {
    await withCheckedContinuation { continuation in
        DispatchQueue.main.async { continuation.resume() }
    }
}

// MARK: - Hosted list

/// A translation page shown in its own window.
struct HostedTranslationList {
    let window: UIWindow
    let scrollView: UIScrollView
    let viewModel: ContentTranslationViewModel
}

/// Shows `viewModel`'s page in a window of `size`, as the reader sees it, once its scroll observers
/// watch the list.
@MainActor
func hostTranslationList(_ viewModel: ContentTranslationViewModel, size: CGSize) async throws -> HostedTranslationList {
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
    // The observers find the list on a later main-queue turn; scrolls before that go unobserved.
    await waitUntil("Scroll observers watch the list") {
        let observers = window.findSubviews(ofType: ScrollDragObserverView.self)
        return !observers.isEmpty && observers.allSatisfy { $0.scrollView === scrollView }
    }
    return HostedTranslationList(window: window, scrollView: scrollView, viewModel: viewModel)
}

@MainActor
func resize(_ window: UIWindow, to size: CGSize) {
    window.frame = CGRect(origin: .zero, size: size)
    window.layoutIfNeeded()
}

/// Waits for `condition`, which the main run loop's scrolls and layout make true.
@MainActor
func waitUntil(
    timeout: TimeInterval = 5,
    _ message: @autoclosure () -> String = "",
    file: StaticString = #filePath,
    line: UInt = #line,
    _ condition: @MainActor () -> Bool
) async {
    let deadline = Date().addingTimeInterval(timeout)
    // Polls often, yielding the main actor to the scrolls and layout between checks.
    while !condition(), Date() < deadline {
        try? await Task.sleep(nanoseconds: 10_000_000)
    }
    XCTAssertTrue(condition(), message(), file: file, line: line)
}

/// Lets a scroll that already ran settle, so tests can check what settling saved.
func waitForScrollToSettle() async {
    try? await Task.sleep(nanoseconds: 500_000_000)
}

/// Starts a drag on the list as the reader would.
///
/// XCTest can't drive the list's pan gesture, so run what each of its observers runs on `.began`.
@MainActor
func readerStartsDragging(_ list: HostedTranslationList) {
    let observers = list.window.findSubviews(ofType: ScrollDragObserverView.self)
    XCTAssertFalse(observers.isEmpty)
    for observer in observers {
        observer.dragBeganAction?()
    }
}
