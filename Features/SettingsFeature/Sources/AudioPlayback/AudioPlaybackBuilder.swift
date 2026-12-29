//
//  AudioPlaybackBuilder.swift
//
//
//  Created by Mohamed Afifi on 2026-10-01.
//

import HelpFeature
import Localization
import ReciterListFeature
import ReciterService
import SwiftUI
import UIKit

@MainActor
struct AudioPlaybackBuilder {
    // MARK: Internal

    /// Opens a help page over a screen, for the reciter list's line about a missing reciter.
    var openHelp: (@MainActor (HelpTopic, UIViewController) -> Void)?

    func build(navigationController: UINavigationController?) -> UIViewController {
        let viewModel = AudioPlaybackViewModel(
            reciterRetriever: ReciterDataRetriever(),
            recentRecitersService: RecentRecitersService(),
            reciterListBuilder: ReciterListBuilder(openHelp: openHelp),
            navigationController: navigationController
        )
        let view = AudioPlaybackView(viewModel: viewModel)
        let viewController = UIHostingController(rootView: view)
        viewController.title = l("audio.playback.title")
        return viewController
    }
}
