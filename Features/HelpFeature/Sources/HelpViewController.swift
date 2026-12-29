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
@MainActor
final class HelpViewController: UIViewController {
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
        view.backgroundColor = .systemBackground
        addWebView()
        addProgressView()
        observeWebView()
        observeViewModel()
        load(viewModel.startURL)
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
        self?.dismiss(animated: true)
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
    }

    private func showBackButton(_ canGoBack: Bool) {
        navigationItem.leftBarButtonItems = canGoBack ? [closeButton, backButton] : [closeButton]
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
        controller.view.backgroundColor = .systemBackground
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
        present(controller, animated: true)
    }

    private func openOutside(_ link: HelpLink) {
        switch link {
        case .page:
            break
        case .web(let url):
            logger.info("Help: open \(url) in the Safari sheet")
            present(SFSafariViewController(url: url), animated: true)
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
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        viewModel.failedLoading(error)
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        viewModel.failedLoading(error)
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
