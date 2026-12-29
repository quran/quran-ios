//
//  AdvancedAudioOptionsBuilder.swift
//  Quran
//
//  Created by Afifi, Mohamed on 3/31/19.
//  Copyright © 2019 Quran.com. All rights reserved.
//

import HelpFeature
import ReciterListFeature
import UIKit
import UIx

@MainActor
public struct AdvancedAudioOptionsBuilder {
    /// - Parameter openHelp: Opens a help page over the sheet. With it, the sheet and its reciter list link to
    ///   their help pages.
    public init(openHelp: (@MainActor (HelpTopic, UIViewController) -> Void)? = nil) {
        self.openHelp = openHelp
    }

    public func build(withListener listener: AdvancedAudioOptionsListener, options: AdvancedAudioOptions) -> UIViewController {
        let viewModel = AdvancedAudioOptionsViewModel(
            options: options,
            reciterListBuilder: ReciterListBuilder(openHelp: openHelp)
        )
        viewModel.listener = listener

        let viewController = AdvancedAudioOptionsViewController(viewModel: viewModel)
        if let openHelp {
            viewModel.openHelp = { [weak viewController] topic in
                guard let viewController else {
                    return
                }
                openHelp(topic, viewController)
            }
        }
        viewController.limitSheetWidthInCompactHeight()
        return viewController
    }

    private let openHelp: (@MainActor (HelpTopic, UIViewController) -> Void)?
}
