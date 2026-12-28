//
//  ReciterListBuilder.swift
//  Quran
//
//  Created by Afifi, Mohamed on 4/6/19.
//  Copyright © 2019 Quran.com. All rights reserved.
//

import QuranAudio
import ReciterService
import UIKit
import UIx

public struct ReciterListBuilder {
    // MARK: Lifecycle

    public init() {}

    // MARK: Public

    /// - Parameters:
    ///   - standalone: Whether the list is presented as its own sheet, rather than pushed.
    ///   - selectedReciter: The reciter the list ticks. Pass it when the current choice isn't saved yet;
    ///     `nil` ticks the saved reciter.
    @MainActor
    public func build(
        withListener listener: ReciterListListener,
        standalone: Bool,
        selectedReciter: Reciter?
    ) -> UIViewController {
        let viewModel = ReciterListViewModel(
            standalone: standalone,
            currentReciter: selectedReciter,
            reciterRetriever: ReciterDataRetriever()
        )
        let viewController = ReciterListViewController(viewModel: viewModel)
        viewModel.listener = listener
        if standalone {
            viewController.limitSheetWidthInCompactHeight()
        }
        return viewController
    }
}
