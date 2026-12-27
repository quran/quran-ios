//
//  TranslationVerseViewController.swift
//  Quran
//
//  Created by Mohamed Afifi on 2022-10-09.
//  Copyright © 2022 Quran.com. All rights reserved.
//

import Combine
import Localization
import MoreMenuFeature
import NoorUI
import QuranLocalization
import SwiftUI
import TranslationService
import TranslationsFeature
import UIx
import VLogging

class TranslationVerseViewController: UIHostingController<TranslationVerseView> {
    // MARK: Lifecycle

    init(
        viewModel: TranslationVerseViewModel,
        moreMenuBuilder: MoreMenuBuilder,
        translationsSelectionBuilder: TranslationsListBuilder
    ) {
        self.viewModel = viewModel
        self.moreMenuBuilder = moreMenuBuilder
        self.translationsSelectionBuilder = translationsSelectionBuilder

        let viewModel = self.viewModel
        let view = TranslationVerseView(viewModel: viewModel)
        super.init(rootView: view)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: Internal

    override func viewDidLoad() {
        super.viewDidLoad()

        configureNavigationBar()

        viewModel.$currentVerse
            .receive(on: DispatchQueue.main)
            .sink { [weak self] verse in
                self?.nextButton?.isEnabled = verse.next != nil
                self?.previousButton?.isEnabled = verse.previous != nil
                self?.updateTitle()
            }
            .store(in: &cancellables)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        let noTranslationsSelected = selectedTranslationsPreferences.selectedTranslationIds.isEmpty
        if firstTime && noTranslationsSelected {
            presentTranslationsSelection()
        }
        firstTime = false
    }

    // MARK: Private

    private let viewModel: TranslationVerseViewModel
    private var cancellables: Set<AnyCancellable> = []

    private var moreButton: UIBarButtonItem?
    private var nextButton: UIBarButtonItem?
    private var previousButton: UIBarButtonItem?

    private let moreMenuBuilder: MoreMenuBuilder
    private let translationsSelectionBuilder: TranslationsListBuilder

    private let selectedTranslationsPreferences = SelectedTranslationsPreferences.shared

    private var firstTime = true

    /// The navigation bar doesn't grow with the text, so the title stops growing before it overflows the bar.
    private let maximumTitleSizeCategory = UIContentSizeCategory.extraExtraExtraLarge

    /// Bold, at the first line's size.
    private var secondLineFont: UIFont {
        let maximumTraits = UITraitCollection(preferredContentSizeCategory: maximumTitleSizeCategory)
        let current = UIFont.preferredFont(forTextStyle: .subheadline)
        let maximum = UIFont.preferredFont(forTextStyle: .subheadline, compatibleWith: maximumTraits)
        return .boldSystemFont(ofSize: min(current.pointSize, maximum.pointSize))
    }

    private func configureNavigationBar() {
        let overflow = NavigationBarButton.overflow { [weak self] in
            self?.settingsTapped()
        }
        let next = NavigationBarButton.secondary(
            image: .nextVerse,
            accessibilityLabel: l("translation.verse.next")
        ) { [weak self] in
            self?.viewModel.next()
        }
        let previous = NavigationBarButton.secondary(
            image: .previousVerse,
            accessibilityLabel: l("translation.verse.previous")
        ) { [weak self] in
            self?.viewModel.previous()
        }

        let arrows: [UIBarButtonItem]
        switch view.effectiveUserInterfaceLayoutDirection {
        case .leftToRight:
            arrows = [next, previous]
        case .rightToLeft:
            arrows = [previous, next]
        @unknown default:
            fatalError("Unhandled case")
        }

        if #available(iOS 16.0, *) {
            navigationItem.trailingItemGroups = [
                UIBarButtonItemGroup(barButtonItems: arrows, representativeItem: nil),
                UIBarButtonItemGroup(barButtonItems: [overflow], representativeItem: nil),
            ]
        } else {
            navigationItem.rightBarButtonItems = [overflow] + arrows.reversed()
        }

        moreButton = overflow
        nextButton = next
        previousButton = previous
    }

    private func settingsTapped() {
        // UIHostingController can move navigation items into trailingItemGroups on iOS 18.
        guard let item = moreButton else {
            return
        }
        logger.info("Verse Translation: Settings button tapped")
        var state = MoreMenuControlsState()
        state.mode = .alwaysOff
        state.translationsSelection = .alwaysOn
        state.arabicText = .alwaysOn
        state.footnotes = .alwaysOn
        state.wordPointer = .alwaysOff
        state.orientation = .alwaysOff
        state.fontSize = .alwaysOn
        state.twoPages = .alwaysOff
        state.verticalScrolling = .alwaysOff
        let viewController = moreMenuBuilder.build(withListener: self, model: MoreMenuModel(isWordPointerActive: false, state: state, isRegularHeight: false))
        presentPopover(viewController, pointingTo: item, permittedArrowDirections: [.up, .down])
    }

    private func updateTitle() {
        let verse = viewModel.currentVerse
        let suraReference: MultipartText = "\(sura: verse.sura)"
        updateTitle(
            firstLine: suraReference,
            secondLine: verse.localizedAyahNumber,
            accessibilityLabel: verse.localizedName
        )
    }

    private func updateTitle(
        firstLine: MultipartText,
        secondLine: String,
        accessibilityLabel: String
    ) {
        let titleView = navigationItem.titleView as? TwoLineNavigationTitleView ?? TwoLineNavigationTitleView(
            firstLineFont: .systemFont(ofSize: 15, weight: .light),
            secondLineFont: secondLineFont
        )
        titleView.firstLineAttributedText = firstLine.attributedString(
            ofSize: .subheadline,
            maximumContentSizeCategory: maximumTitleSizeCategory
        )
        titleView.secondLineFont = secondLineFont
        titleView.secondLine = secondLine
        titleView.isAccessibilityElement = true
        titleView.accessibilityLabel = accessibilityLabel
        if navigationItem.titleView == nil {
            navigationItem.titleView = titleView
        }
    }
}

extension TranslationVerseViewController: MoreMenuListener {
    private class TranslationsSelectionNavigationController: BaseNavigationController {}

    func onTranslationsSelectionsTapped() {
        dismissToPresent {
            self.presentTranslationsSelection()
        }
    }

    private func presentTranslationsSelection() {
        let controller = translationsSelectionBuilder.build()
        let navigationController = TranslationsSelectionNavigationController(rootViewController: controller)
        controller.navigationItem.leftBarButtonItem = NavigationBarButton.close { [weak self] in
            self?.onTranslationsSelectionDoneTapped()
        }
        present(navigationController, animated: true, completion: nil)
    }

    private func onTranslationsSelectionDoneTapped() {
        logger.info("Quran: translations selection dismissed")
        dismiss(animated: true)
    }

    func onIsWordPointerActiveUpdated(to isWordPointerActive: Bool) {
        fatalError("Not supported in the translation verse screen.")
    }
}
