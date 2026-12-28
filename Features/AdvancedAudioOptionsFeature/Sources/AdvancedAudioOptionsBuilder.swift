//
//  AdvancedAudioOptionsBuilder.swift
//  Quran
//
//  Created by Afifi, Mohamed on 3/31/19.
//  Copyright © 2019 Quran.com. All rights reserved.
//

import ReciterListFeature
import UIKit
import UIx

@MainActor
public struct AdvancedAudioOptionsBuilder {
    public init() {
    }

    public func build(withListener listener: AdvancedAudioOptionsListener, options: AdvancedAudioOptions) -> UIViewController {
        let viewModel = AdvancedAudioOptionsViewModel(
            options: options,
            reciterListBuilder: ReciterListBuilder()
        )
        viewModel.listener = listener

        let viewController = AdvancedAudioOptionsViewController(viewModel: viewModel)
        viewController.limitSheetWidthInCompactHeight()
        return viewController
    }
}
