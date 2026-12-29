//
//  HelpViewModelTests.swift
//

import XCTest
@testable import HelpFeature

@MainActor
final class HelpViewModelTests: XCTestCase {
    // MARK: Internal

    func test_startsLoadingTheStartPage() {
        let sut = makeSUT()

        XCTAssertEqual(sut.pageURL, startURL)
        XCTAssertTrue(sut.isLoading)
        XCTAssertFalse(sut.canGoBack)
    }

    func test_finishedLoading_showsThePageAndWhetherItCanGoBack() {
        let sut = makeSUT()
        let next = URL(string: "https://help.example.com/help/sign-in?theme=auto")!

        sut.startedLoading(next)
        sut.finishedLoading(next, canGoBack: true)

        XCTAssertTrue(sut.isLoaded)
        XCTAssertTrue(sut.canGoBack)
        XCTAssertEqual(sut.pageURL, next)
    }

    func test_progress_showsOnlyWhileLoading() {
        let sut = makeSUT()

        sut.progressed(to: 0.4)
        guard case .loading(let progress) = sut.phase else {
            return XCTFail("Expected a loading page, got \(sut.phase)")
        }
        XCTAssertEqual(progress, 0.4)

        sut.finishedLoading(startURL, canGoBack: false)
        sut.progressed(to: 1)
        XCTAssertTrue(sut.isLoaded)
    }

    func test_failedLoading_withoutAConnection_saysSo_andRetriesTheSamePage() {
        let sut = makeSUT()

        sut.failedLoading(URLError(.notConnectedToInternet))

        guard case .failed(let error) = sut.phase else {
            return XCTFail("Expected a failed page, got \(sut.phase)")
        }
        XCTAssertEqual((error as? URLError)?.code, .notConnectedToInternet)
        XCTAssertEqual(sut.retryURL, startURL)
    }

    func test_startedLoading_afterAFailure_showsLoadingAgain() {
        let sut = makeSUT()
        sut.failedLoading(URLError(.timedOut))

        sut.startedLoading(sut.retryURL)

        XCTAssertTrue(sut.isLoading)
    }

    func test_aCancelledLoad_isNotAFailure() {
        let sut = makeSUT()

        // A link that left for the Safari sheet, then a page the reader left before it loaded.
        sut.failedLoading(NSError(domain: "WebKitErrorDomain", code: 102))
        XCTAssertTrue(sut.isLoaded)

        sut.startedLoading(startURL)
        sut.failedLoading(URLError(.cancelled))
        XCTAssertTrue(sut.isLoaded)
    }

    func test_shareURL_isTheCurrentPageWithoutWhatTheAppAdded() {
        let sut = makeSUT()
        XCTAssertEqual(sut.shareURL.absoluteString, "https://help.example.com/help/reading-bookmark")

        sut.navigated(to: URL(string: "https://help.example.com/help/sign-out?theme=dark&app=x")!, canGoBack: true)

        XCTAssertEqual(sut.shareURL.absoluteString, "https://help.example.com/help/sign-out")
        XCTAssertTrue(sut.canGoBack)
    }

    func test_link_followsTheHelpAddress() {
        let sut = makeSUT()
        let form = URL(string: "https://docs.google.com/forms/d/e/abc/viewform")!

        XCTAssertEqual(sut.link(for: URL(string: "https://help.example.com/help/notes")!), .page)
        XCTAssertEqual(sut.link(for: form), .web(form))
    }

    // MARK: Private

    private let startURL = URL(string: "https://help.example.com/help/reading-bookmark?icon=blue&theme=auto&app=3.1.4%20(1)%7CiPhone18,3%7C27.2")!

    private func makeSUT() -> HelpViewModel {
        HelpViewModel(address: HelpAddress(base: URL(string: "https://help.example.com/help/")!), startURL: startURL)
    }
}

private extension HelpViewModel {
    var isLoading: Bool {
        if case .loading = phase {
            true
        } else {
            false
        }
    }

    var isLoaded: Bool {
        if case .loaded = phase {
            true
        } else {
            false
        }
    }
}
