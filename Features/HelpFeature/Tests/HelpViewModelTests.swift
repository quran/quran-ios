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

    // MARK: - Search

    func test_search_showsOnceAPageSaysItCanSearch() {
        let sut = makeSUT()
        XCTAssertFalse(sut.canSearch)

        sut.finishedLoading(startURL, canGoBack: false)
        XCTAssertFalse(sut.canSearch)

        sut.checkedSearch(found: true, page: sut.pageNumber)
        XCTAssertTrue(sut.canSearch)
    }

    func test_search_staysHiddenForAPageThatCannotSearch() {
        let sut = makeSUT()
        sut.finishedLoading(startURL, canGoBack: false)

        sut.checkedSearch(found: false, page: sut.pageNumber)
        sut.search(for: "bookmark")

        XCTAssertFalse(sut.canSearch)
        XCTAssertEqual(textsSent, [])
    }

    func test_search_handsThePageEachText_andAnEmptyOneWhenCancelled() {
        let sut = makeSearchingSUT()

        sut.search(for: "b")
        sut.search(for: "bokmark")
        sut.search(for: "")

        XCTAssertEqual(textsSent, ["b", "bokmark", ""])
        XCTAssertEqual(searchesEnded, 0)
    }

    func test_startedLoading_endsTheSearch_andKeepsTheBar() {
        let sut = makeSearchingSUT()
        sut.search(for: "bokmark")

        sut.startedLoading(nextURL)

        XCTAssertEqual(searchesEnded, 1)
        XCTAssertEqual(sut.searchText, "")
        XCTAssertTrue(sut.canSearch)
        // The page that is leaving is not asked for anything more.
        XCTAssertEqual(textsSent, ["bokmark"])
    }

    func test_search_whileAPageLoads_reachesItOnceItCanSearch() {
        let sut = makeSearchingSUT()
        sut.startedLoading(nextURL)

        sut.search(for: "sign")
        XCTAssertEqual(textsSent, [])

        sut.finishedLoading(nextURL, canGoBack: true)
        sut.checkedSearch(found: true, page: sut.pageNumber)
        XCTAssertEqual(textsSent, ["sign"])
        XCTAssertEqual(sut.searchText, "sign")
    }

    // A page that comes back from the history can still show the results it had when the reader left it.
    func test_aPageThatFinishedLoading_isToldTheBarIsEmpty() {
        let sut = makeSearchingSUT()
        sut.search(for: "bokmark")
        sut.startedLoading(nextURL)
        sut.finishedLoading(nextURL, canGoBack: true)
        sut.checkedSearch(found: true, page: sut.pageNumber)
        textsSent = []

        sut.startedLoading(startURL)
        sut.finishedLoading(startURL, canGoBack: false)
        sut.checkedSearch(found: true, page: sut.pageNumber)

        XCTAssertEqual(textsSent, [""])
    }

    func test_aPageThatCannotSearch_afterOneThatCould_endsTheSearchAndHidesTheBar() {
        let sut = makeSearchingSUT()
        sut.startedLoading(nextURL)
        sut.search(for: "sign")
        sut.finishedLoading(nextURL, canGoBack: true)
        searchesEnded = 0

        sut.checkedSearch(found: false, page: sut.pageNumber)

        XCTAssertFalse(sut.canSearch)
        XCTAssertEqual(searchesEnded, 1)
        XCTAssertEqual(sut.searchText, "")
        XCTAssertEqual(textsSent, [])
    }

    func test_aFailedPage_endsTheSearchAndHidesTheBar() {
        let sut = makeSearchingSUT()
        sut.search(for: "bokmark")
        sut.startedLoading(nextURL)
        searchesEnded = 0

        sut.failedLoading(URLError(.notConnectedToInternet))

        XCTAssertFalse(sut.canSearch)
        XCTAssertEqual(searchesEnded, 1)

        // The page that loads on a retry brings the bar back.
        sut.startedLoading(sut.retryURL)
        sut.finishedLoading(sut.retryURL, canGoBack: true)
        sut.checkedSearch(found: true, page: sut.pageNumber)
        XCTAssertTrue(sut.canSearch)
    }

    func test_anAnswerThatComesAfterThePageWasLeft_isIgnored() {
        let sut = makeSUT()
        sut.finishedLoading(startURL, canGoBack: false)
        sut.startedLoading(nextURL)

        sut.checkedSearch(found: true, page: sut.pageNumber)

        XCTAssertFalse(sut.canSearch)
        XCTAssertEqual(textsSent, [])
    }

    // Regression: a page that is torn down before it answers, answers no. That answer can arrive after the
    // next page has loaded and said yes, and it used to take the search bar away from that page.
    func test_aNoFromAPageThatWasLeft_doesNotTakeTheBarFromTheNextPage() {
        let sut = makeSUT()
        sut.finishedLoading(startURL, canGoBack: false)
        let asked = sut.pageNumber
        sut.startedLoading(nextURL)
        sut.finishedLoading(nextURL, canGoBack: true)
        sut.checkedSearch(found: true, page: sut.pageNumber)
        sut.search(for: "sign")

        sut.checkedSearch(found: false, page: asked)

        XCTAssertTrue(sut.canSearch)
        XCTAssertEqual(sut.searchText, "sign")
        XCTAssertEqual(searchesEnded, 0)
    }

    func test_aCancelledLoad_handsThePageThatStaysWhatWasTypedMeanwhile() {
        let sut = makeSearchingSUT()
        sut.startedLoading(nextURL)
        sut.search(for: "sign")

        sut.failedLoading(URLError(.cancelled))
        sut.checkedSearch(found: true, page: sut.pageNumber)

        XCTAssertTrue(sut.canSearch)
        XCTAssertEqual(textsSent, ["sign"])
    }

    // Regression: WebKit reports some pages that come back from the history as cancelled loads, and the bar
    // stayed hidden on a page that could search.
    func test_aPageThatComesBackAsACancelledLoad_showsTheBarAgain() {
        let sut = makeSearchingSUT()
        sut.startedLoading(nextURL)
        sut.finishedLoading(nextURL, canGoBack: true)
        sut.checkedSearch(found: false, page: sut.pageNumber)
        XCTAssertFalse(sut.canSearch)

        sut.startedLoading(startURL)
        sut.failedLoading(URLError(.cancelled))
        sut.checkedSearch(found: true, page: sut.pageNumber)

        XCTAssertTrue(sut.canSearch)
    }

    func test_aFailedPage_keepsTheBarHiddenWhateverItAnswers() {
        let sut = makeSearchingSUT()
        sut.startedLoading(nextURL)
        sut.failedLoading(URLError(.timedOut))

        sut.checkedSearch(found: true, page: sut.pageNumber)

        XCTAssertFalse(sut.canSearch)
        XCTAssertEqual(textsSent, [])
    }

    // MARK: Private

    private var textsSent: [String] = []
    private var searchesEnded = 0

    private let nextURL = URL(string: "https://help.example.com/help/sign-in?theme=auto&search=app")!
    private let startURL = URL(string: "https://help.example.com/help/reading-bookmark?icon=blue&theme=auto&app=3.1.4%20(1)%7CiPhone18,3%7C27.2&search=app")!

    private func makeSUT() -> HelpViewModel {
        let sut = HelpViewModel(address: HelpAddress(base: URL(string: "https://help.example.com/help/")!), startURL: startURL)
        sut.showResults = { [weak self] text in self?.textsSent.append(text) }
        sut.endSearch = { [weak self] in self?.searchesEnded += 1 }
        return sut
    }

    /// A screen whose first page has loaded and can search, with nothing typed yet.
    private func makeSearchingSUT() -> HelpViewModel {
        let sut = makeSUT()
        sut.finishedLoading(startURL, canGoBack: false)
        sut.checkedSearch(found: true, page: sut.pageNumber)
        textsSent = []
        return sut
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
