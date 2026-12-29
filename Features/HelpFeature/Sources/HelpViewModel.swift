//
//  HelpViewModel.swift
//

import Foundation
import VLogging

/// What the help screen shows around its web page: whether a page is loading, whether it failed, where its
/// buttons lead, and what its search bar asks the page to find.
///
/// The page does the searching and shows the results in place of its content. The search bar only hands it
/// the text, so the page on screen always shows what the bar says.
@MainActor
final class HelpViewModel: ObservableObject {
    enum Phase {
        /// A page is loading. `progress` runs from 0 to 1.
        case loading(progress: Double)
        case loaded
        /// The page could not load. The error is the system's, which words it in the device's language,
        /// such as "The Internet connection appears to be offline."
        case failed(Error)
    }

    // MARK: Lifecycle

    init(address: HelpAddress, startURL: URL) {
        self.address = address
        self.startURL = startURL
        pageURL = startURL
    }

    // MARK: Internal

    /// The page the screen opens with.
    let startURL: URL

    @Published private(set) var phase = Phase.loading(progress: 0)
    @Published private(set) var canGoBack = false
    /// The page the web view shows, or the one it is loading.
    @Published private(set) var pageURL: URL

    /// Whether the screen shows its search bar. It does once a page has loaded that can search, and until a
    /// page fails or cannot. It stays while the next page loads, so it does not come and go with every link.
    @Published private(set) var canSearch = false
    /// The text in the search bar.
    private(set) var searchText = ""
    /// Counts the times the page on screen may have changed: a load started or finished. The screen notes it
    /// when it asks a page whether it can search, so an answer about a page the reader has left is told apart.
    private(set) var pageNumber = 0

    /// Asks the page to show the results for a text in place of its content, or to put its content back when
    /// the text is empty. The screen sets it.
    var showResults: (String) -> Void = { _ in }
    /// Empties the search bar and closes it. The screen sets it.
    var endSearch: () -> Void = {}

    /// The address to hand to another person: the current page without what the app added to it.
    var shareURL: URL {
        address.shareable(pageURL)
    }

    /// The page to load again after a failure.
    var retryURL: URL {
        pageURL
    }

    func link(for url: URL) -> HelpLink {
        address.link(for: url)
    }

    func startedLoading(_ url: URL?) {
        if let url {
            pageURL = url
        }
        phase = .loading(progress: 0)
        pageNumber += 1
        // The results belong to the page that is leaving.
        closeSearch()
    }

    func progressed(to progress: Double) {
        if case .loading = phase {
            phase = .loading(progress: progress)
        }
    }

    func finishedLoading(_ url: URL?, canGoBack: Bool) {
        if let url {
            pageURL = url
        }
        self.canGoBack = canGoBack
        phase = .loaded
        pageNumber += 1
    }

    func navigated(to url: URL?, canGoBack: Bool) {
        if let url {
            pageURL = url
        }
        self.canGoBack = canGoBack
    }

    func failedLoading(_ error: Error) {
        // A link the screen sent elsewhere, or a page the reader left before it loaded, is not a failure.
        guard !Self.isCancellation(error) else {
            if case .loading = phase {
                phase = .loaded
            }
            return
        }
        logger.error("Help: failed to load \(shareURL): \(error)")
        phase = .failed(error)
        closeSearch()
        canSearch = false
    }

    // MARK: - Search

    /// The page on screen has said whether it can search. The screen asks it whenever a load ends: the page
    /// that loaded, or the page that stays when a load is cancelled.
    ///
    /// A page can when it has the `helpSearch` function. A help center from before that function still has
    /// its own search field, and the screen leaves the searching to it.
    ///
    /// - Parameter page: The `pageNumber` when the screen asked. A page that is torn down before it answers
    ///   answers no, and that can come after the next page has loaded.
    func checkedSearch(found: Bool, page: Int) {
        // An answer that comes once the reader has left the page says nothing about the next one.
        guard page == pageNumber, case .loaded = phase else {
            return
        }
        guard found else {
            closeSearch()
            canSearch = false
            return
        }
        canSearch = true
        // Hands over what the reader typed while a page loaded. The empty text matters too: a page that
        // comes back from the history can still show the results it had when the reader left it.
        showResults(searchText)
    }

    /// The reader changed the text in the search bar. Cancelling the search leaves it empty.
    func search(for text: String) {
        searchText = text
        // A page that is still loading gets the text once it has said it can search.
        guard canSearch, case .loaded = phase else {
            return
        }
        showResults(text)
    }

    // MARK: Private

    private let address: HelpAddress

    private func closeSearch() {
        guard canSearch else {
            return
        }
        searchText = ""
        endSearch()
    }

    private static func isCancellation(_ error: Error) -> Bool {
        let error = error as NSError
        // 102 is WebKit's "frame load interrupted", which it reports for a navigation the screen cancelled.
        return (error.domain == NSURLErrorDomain && error.code == NSURLErrorCancelled)
            || (error.domain == "WebKitErrorDomain" && error.code == 102)
    }
}
