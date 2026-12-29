//
//  SettingsBuilder.swift
//  Quran
//
//  Created by Afifi, Mohamed on 3/31/19.
//  Copyright © 2019 Quran.com. All rights reserved.
//

import AppDependencies
import AppIconFeature
import AudioDownloadsFeature
import HelpFeature
import Localization
import ReadingSelectorFeature
import SettingsService
import SwiftUI
import TranslationsFeature
import UIKit

@MainActor
public struct SettingsBuilder {
    // MARK: Lifecycle

    public init(container: AppDependencies) {
        self.container = container
    }

    // MARK: Public

    public func build(navigationController: UINavigationController) -> UIViewController {
        let viewModel = SettingsRootViewModel(
            analytics: container.analytics,
            reviewService: ReviewService(analytics: container.analytics),
            authenticationClient: container.authenticationClient,
            quranDataService: container.quranDataService,
            legacyDataImportCoordinator: container.legacyDataImportCoordinator,
            likelyReadingBookmark: container.likelyReadingBookmark,
            audioPlaybackBuilder: AudioPlaybackBuilder(openHelp: { [container] topic, presenter in
                HelpBuilder(container: container).present(topic, from: presenter)
            }),
            audioDownloadsBuilder: AudioDownloadsBuilder(container: container),
            translationsListBuilder: TranslationsListBuilder(container: container),
            readingSelectorBuilder: ReadingSelectorBuilder(container: container),
            diagnosticsBuilder: DiagnosticsBuilder(container: container),
            appIconService: container.appIconService(),
            appIconBuilder: AppIconBuilder(container: container),
            accountSyncBuilder: AccountSyncBuilder(container: container),
            openHelpPage: { [container, weak navigationController] topic in
                guard let navigationController else {
                    return
                }
                HelpBuilder(container: container).present(topic, from: navigationController)
            },
            navigationController: navigationController
        )
        let view = SettingsRootView(viewModel: viewModel)
        let viewController = UIHostingController(rootView: view)
        viewController.title = l("tab.settings")
        return viewController
    }

    // MARK: Internal

    let container: AppDependencies
}
