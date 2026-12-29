//
//  HelpBuilder.swift
//

import AppDependencies
import FeaturesSupport
import Localization
import NoorUI
import SystemDependencies
import UIKit
import VLogging

/// Opens the help center inside the app.
///
/// Any screen can send the reader to the page about what it shows:
///
///     HelpBuilder(container: container).present(.readingBookmark, from: viewController)
@MainActor
public struct HelpBuilder {
    // MARK: Lifecycle

    public init(container: AppDependencies) {
        self.container = container
    }

    // MARK: Public

    /// The help screen in its own navigation controller, ready to present.
    /// - Parameter topic: The page to open, or `nil` for the help center's home page.
    public func build(topic: HelpTopic? = nil) -> UIViewController {
        let address = HelpAddress(base: container.helpURL)
        let startURL = address.page(
            topic,
            languageCode: Locale.preferredLanguageLocale.languageCode,
            iconID: container.appIconService().currentOption.id,
            appearance: ThemeService.shared.appearanceMode,
            appDetails: AppSupportDetails.current(bundle: DefaultSystemBundle())
        )
        let viewModel = HelpViewModel(address: address, startURL: startURL)
        return UINavigationController(rootViewController: HelpViewController(viewModel: viewModel))
    }

    /// Shows the help screen over `presenter`.
    /// - Parameter topic: The page to open, or `nil` for the help center's home page.
    public func present(_ topic: HelpTopic? = nil, from presenter: UIViewController) {
        logger.info("Help: open \(topic?.rawValue ?? "home")")
        presenter.present(build(topic: topic), animated: true)
    }

    // MARK: Internal

    let container: AppDependencies
}
