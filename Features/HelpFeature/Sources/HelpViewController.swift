//
//  HelpViewController.swift
//

import Combine
import Localization
import NoorUI
import SafariServices
import SwiftUI
import UIKit
import VLogging
import WebKit

/// Shows the help center's pages inside the app, under the app's own navigation bar.
///
/// Only help pages load here. A link to any other web page opens in the in-app Safari sheet, and a link that
/// is not a web page, such as `mailto:`, goes to the system.
///
/// The search bar is the app's, and the results are the page's: the bar hands each text to the page's
/// `helpSearch` function, and the page shows the results in place of its content.
@MainActor
final class HelpViewController: UIViewController, UISearchBarDelegate {
    // MARK: Lifecycle

    init(viewModel: HelpViewModel) {
        self.viewModel = viewModel
        super.init(nibName: nil, bundle: nil)
        title = l("help.title")
        navigationItem.largeTitleDisplayMode = .never
        navigationItem.rightBarButtonItem = shareButton
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: Internal

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = HelpPageColors.background
        // Keeps the search inside this screen, so the web view stays in reach under it.
        definesPresentationContext = true
        addWebView()
        addProgressView()
        observeWebView()
        observeViewModel()
        load(viewModel.startURL)
    }

    // MARK: - Search bar

    func searchBarTextDidBeginEditing(_ searchBar: UISearchBar) {
        // A page still coasting from a swipe would carry on under the results, and they would open part way down.
        let scrollView = webView.scrollView
        scrollView.setContentOffset(scrollView.contentOffset, animated: false)
    }

    func searchBar(_ searchBar: UISearchBar, textDidChange searchText: String) {
        // What the reader types stays out of the logs.
        logger.debug("Help: search text changed, \(searchText.count) characters")
        viewModel.search(for: searchText)
    }

    func searchBarSearchButtonClicked(_ searchBar: UISearchBar) {
        logger.info("Help: search key")
        // The results are already on the page. The key only gets the keyboard out of their way.
        searchBar.endEditing(true)
    }

    func searchBarCancelButtonClicked(_ searchBar: UISearchBar) {
        logger.info("Help: search cancel")
        // UIKit empties the bar without saying the text changed.
        viewModel.search(for: "")
    }

    // MARK: Private

    private let viewModel: HelpViewModel
    private var cancellables: Set<AnyCancellable> = []
    private var observations: [NSKeyValueObservation] = []
    private var errorController: UIViewController?

    private lazy var webView: WKWebView = {
        let configuration = WKWebViewConfiguration()
        // A clip plays in its place on the page; without this, iPhone takes it full screen.
        configuration.allowsInlineMediaPlayback = true
        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.allowsBackForwardNavigationGestures = true
        // Shows the app's background, not white, until a page has drawn.
        webView.isOpaque = false
        webView.backgroundColor = .clear
        webView.translatesAutoresizingMaskIntoConstraints = false
        return webView
    }()

    private lazy var progressView: UIProgressView = {
        let progressView = UIProgressView(progressViewStyle: .bar)
        progressView.translatesAutoresizingMaskIntoConstraints = false
        progressView.accessibilityLabel = l("accessibility.loading")
        return progressView
    }()

    private lazy var closeButton = NavigationBarButton.close { [weak self] in
        // While searching, `self.dismiss` would close only the search.
        self?.presentingViewController?.dismiss(animated: true)
    }

    private lazy var backButton = NavigationBarButton.secondary(
        image: .navigateBack,
        accessibilityLabel: l("help.back")
    ) { [weak self] in
        self?.webView.goBack()
    }

    private lazy var shareButton = NavigationBarButton.share(accessibilityLabel: l("ayah.menu.share")) { [weak self] in
        self?.share()
    }

    /// Answers whether the page has the `helpSearch` function.
    ///
    /// WebKit can say that a page has finished loading before the page's script has run, and the script is
    /// what adds the function. So an answer of no waits until the script has had its turn: it runs before
    /// `DOMContentLoaded`, or at the latest before `load`.
    private static let canSearchScript = """
    const canSearch = () => typeof window.helpSearch === 'function';
    if (!canSearch() && document.readyState !== 'complete') {
        await new Promise(resolve => {
            document.addEventListener('DOMContentLoaded', resolve, { once: true });
            window.addEventListener('load', resolve, { once: true });
        });
    }
    return canSearch();
    """

    private lazy var search = NavigationSearch(
        placeholder: l("help.search"),
        delegate: self,
        hidesNavigationBarDuringPresentation: false
    )

    private func addWebView() {
        view.addSubview(webView)
        NSLayoutConstraint.activate([
            webView.topAnchor.constraint(equalTo: view.topAnchor),
            webView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            webView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            webView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
        ])
    }

    private func addProgressView() {
        view.addSubview(progressView)
        NSLayoutConstraint.activate([
            progressView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            progressView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            progressView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
        ])
    }

    private func observeWebView() {
        observations = [
            webView.observe(\.estimatedProgress, options: [.new]) { [weak self] webView, _ in
                Task { @MainActor in self?.viewModel.progressed(to: webView.estimatedProgress) }
            },
            // A page can change its own address without loading, such as a jump to a line on the same page.
            webView.observe(\.url, options: [.new]) { [weak self] webView, _ in
                Task { @MainActor in self?.viewModel.navigated(to: webView.url, canGoBack: webView.canGoBack) }
            },
            webView.observe(\.canGoBack, options: [.new]) { [weak self] webView, _ in
                Task { @MainActor in self?.viewModel.navigated(to: webView.url, canGoBack: webView.canGoBack) }
            },
        ]
    }

    private func observeViewModel() {
        viewModel.$canGoBack
            .removeDuplicates()
            .sink { [weak self] canGoBack in self?.showBackButton(canGoBack) }
            .store(in: &cancellables)
        viewModel.$phase
            .sink { [weak self] phase in self?.show(phase) }
            .store(in: &cancellables)
        viewModel.$canSearch
            .removeDuplicates()
            .sink { [weak self] canSearch in self?.showSearchBar(canSearch) }
            .store(in: &cancellables)
        viewModel.showResults = { [weak self] text in self?.showResults(for: text) }
        viewModel.endSearch = { [weak self] in
            self?.search.searchBar.text = ""
            self?.search.deactivate()
        }
    }

    private func showBackButton(_ canGoBack: Bool) {
        navigationItem.leftBarButtonItems = canGoBack ? [closeButton, backButton] : [closeButton]
    }

    private func showSearchBar(_ canSearch: Bool) {
        if canSearch {
            // The bar stays while the page scrolls: a reader far down a long page can still search.
            search.install(in: navigationItem, hidesSearchBarWhenScrolling: false)
        } else {
            search.remove(from: navigationItem)
        }
        // On a Mac the bar is an item beside Share.
        navigationItem.rightBarButtonItems = [shareButton] + (canSearch ? [search.barButtonItem].compactMap { $0 } : [])
    }

    /// Asks the page on screen whether it can search. The screen asks whenever a load ends: the page that
    /// loaded, or the page that stays when a load is cancelled. WebKit reports some pages that come back from
    /// the history as cancelled loads.
    private func checkSearch() {
        let page = viewModel.pageNumber
        webView.callAsyncJavaScript(Self.canSearchScript, arguments: [:], in: nil, in: .page) { [weak self] result in
            // A page that cannot answer, such as one that failed to load, cannot search either.
            let found = (try? result.get()) as? Bool ?? false
            self?.viewModel.checkedSearch(found: found, page: page)
        }
    }

    /// Hands a text to the page, which shows the results for it, or its own content again for an empty text.
    private func showResults(for text: String) {
        // The text goes as an argument, never inside the script, so nothing typed can run as code.
        webView.callAsyncJavaScript("window.helpSearch(text)", arguments: ["text": text], in: nil, in: .page) { result in
            if case .failure(let error) = result {
                // Without the error's details, which could carry the search text to Crashlytics.
                logger.error("Help: the page did not search: \(error.localizedDescription)")
            }
        }
    }

    private func show(_ phase: HelpViewModel.Phase) {
        switch phase {
        case .loading(let progress):
            hideError()
            progressView.isHidden = false
            progressView.setProgress(Float(progress), animated: progress > Double(progressView.progress))
        case .loaded:
            hideError()
            progressView.isHidden = true
            progressView.progress = 0
        case .failed(let error):
            progressView.isHidden = true
            progressView.progress = 0
            showError(error)
        }
    }

    private func showError(_ error: Error) {
        hideError()
        let statusView = ContentStatusView(state: .error(error) { [weak self] in self?.retry() })
        let controller = UIHostingController(rootView: statusView)
        // The same color as the empty screen before it and the page after it, so a failed load and a retry
        // do not flip between two backgrounds.
        controller.view.backgroundColor = HelpPageColors.background
        controller.view.translatesAutoresizingMaskIntoConstraints = false
        addChild(controller)
        view.insertSubview(controller.view, belowSubview: progressView)
        NSLayoutConstraint.activate([
            controller.view.topAnchor.constraint(equalTo: view.topAnchor),
            controller.view.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            controller.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            controller.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
        ])
        controller.didMove(toParent: self)
        errorController = controller
    }

    private func hideError() {
        guard let errorController else {
            return
        }
        errorController.willMove(toParent: nil)
        errorController.view.removeFromSuperview()
        errorController.removeFromParent()
        self.errorController = nil
    }

    private func load(_ url: URL) {
        viewModel.startedLoading(url)
        webView.load(URLRequest(url: url))
    }

    private func retry() {
        logger.info("Help: retry \(viewModel.shareURL)")
        load(viewModel.retryURL)
    }

    private func share() {
        let url = viewModel.shareURL
        logger.info("Help: share \(url)")
        let controller = UIActivityViewController(activityItems: [url], applicationActivities: nil)
        controller.popoverPresentationController?.barButtonItem = shareButton
        presentOverSearch(controller)
    }

    /// Shows a screen over this one. UIKit can show an open search as a screen over this one, and a screen
    /// that already has one over it cannot show another, so the new screen then goes over the search.
    private func presentOverSearch(_ controller: UIViewController) {
        (presentedViewController ?? self).present(controller, animated: true)
    }

    private func openOutside(_ link: HelpLink) {
        switch link {
        case .page:
            break
        case .web(let url):
            logger.info("Help: open \(url) in the Safari sheet")
            presentOverSearch(SFSafariViewController(url: url))
        case .system(let url):
            logger.info("Help: hand \(url) to the system")
            UIApplication.shared.open(url)
        }
    }
}

extension HelpViewController: WKNavigationDelegate {
    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction) async -> WKNavigationActionPolicy {
        // A frame inside a page loads what the page asks for. Only the page itself is kept to the help center.
        guard navigationAction.targetFrame?.isMainFrame != false, let url = navigationAction.request.url else {
            return .allow
        }
        switch viewModel.link(for: url) {
        case .page:
            guard navigationAction.targetFrame == nil else {
                return .allow
            }
            // A link that asks for a new window has none to open in, so it loads here.
            webView.load(navigationAction.request)
            return .cancel
        case let link:
            openOutside(link)
            return .cancel
        }
    }

    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        viewModel.startedLoading(webView.url)
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        viewModel.finishedLoading(webView.url, canGoBack: webView.canGoBack)
        checkSearch()
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        viewModel.failedLoading(error)
        checkSearch()
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        viewModel.failedLoading(error)
        checkSearch()
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        // iOS stopped the page's process, which leaves the page blank. Load it again.
        load(viewModel.retryURL)
    }
}

extension HelpViewController: WKUIDelegate {
    func webView(
        _ webView: WKWebView,
        createWebViewWith configuration: WKWebViewConfiguration,
        for navigationAction: WKNavigationAction,
        windowFeatures: WKWindowFeatures
    ) -> WKWebView? {
        // The link was already handled when it was decided: there is never a second web view.
        nil
    }
}
