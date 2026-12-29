//
//  ReciterListBuilder.swift
//  Quran
//
//  Created by Afifi, Mohamed on 4/6/19.
//  Copyright © 2019 Quran.com. All rights reserved.
//

import HelpFeature
import QuranAudio
import ReciterService
import UIKit
import UIx

public struct ReciterListBuilder {
    // MARK: Lifecycle

    /// - Parameter openHelp: Opens a help page over the list. With it, the list ends with a line for someone
    ///   who can't find their reciter.
    public init(openHelp: (@MainActor (HelpTopic, UIViewController) -> Void)? = nil) {
        self.openHelp = openHelp
    }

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
        if let openHelp {
            viewModel.openHelp = { [weak viewController] topic in
                guard let viewController else {
                    return
                }
                openHelp(topic, viewController)
            }
        }
        if standalone {
            viewController.limitSheetWidthInCompactHeight()
        }
        return viewController
    }

    // MARK: Private

    private let openHelp: (@MainActor (HelpTopic, UIViewController) -> Void)?
}
