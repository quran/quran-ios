//
//  HelpViewModel.swift
//

import Foundation
import VLogging

/// What the help screen shows around its web page: whether a page is loading, whether it failed, and where
/// its buttons lead.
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
    }

    // MARK: Private

    private let address: HelpAddress

    private static func isCancellation(_ error: Error) -> Bool {
        let error = error as NSError
        // 102 is WebKit's "frame load interrupted", which it reports for a navigation the screen cancelled.
        return (error.domain == NSURLErrorDomain && error.code == NSURLErrorCancelled)
            || (error.domain == "WebKitErrorDomain" && error.code == 102)
    }
}
