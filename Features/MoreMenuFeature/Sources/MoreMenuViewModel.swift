//
//  MoreMenuViewModel.swift
//  Quran
//
//  Created by Afifi, Mohamed on 4/1/19.
//  Copyright © 2019 Quran.com. All rights reserved.
//

import Combine
import HelpFeature
import NoorUI
import QuranText
import QuranTextKit
import VLogging
import WordTextService

@MainActor
public protocol MoreMenuListener: AnyObject {
    func onTranslationsSelectionsTapped()
    func onIsWordPointerActiveUpdated(to isWordPointerActive: Bool)
}

@MainActor
final class MoreMenuViewModel: ObservableObject {
    // MARK: Lifecycle

    init(model: MoreMenuModel) {
        self.model = model
        state = model.state

        mode = preferences.quranMode
        wordPointerEnabled = model.isWordPointerActive
        wordPointerType = wordTextPreferences.wordTextType
        translationFontSize = fontSizePreferences.translationFontSize
        arabicFontSize = fontSizePreferences.arabicFontSize
        twoPagesEnabled = TwoPagesUtils.resolvedPreference(preferences.twoPagesEnabled, isRegularHeight: model.isRegularHeight)
        verticalScrollingEnabled = preferences.verticalScrollingEnabled
        showLinePageDividers = preferences.showLinePageDividers
        showLinePageSidelines = preferences.showLinePageSidelines
        showArabicText = preferences.showArabicInTranslation
        showFootnotes = preferences.showFootnotesInTranslation
        indicatorVisibility = preferences.ayahIndicatorVisibility
        appearanceMode = themeService.appearanceMode

        $mode
            .dropFirst()
            .sink { [weak self] newValue in
                logger.info("More Menu: set quran model \(newValue)")
                self?.preferences.quranMode = newValue
            }
            .store(in: &cancellables)

        $wordPointerEnabled
            .dropFirst()
            .sink { [weak self] newValue in
                logger.info("More Menu: set is word pointer active \(newValue)")
                self?.listener?.onIsWordPointerActiveUpdated(to: newValue)
            }
            .store(in: &cancellables)

        $wordPointerType
            .dropFirst()
            .sink { [weak self] newValue in
                logger.info("More Menu: set word pointer type \(newValue)")
                self?.wordTextPreferences.wordTextType = newValue
            }
            .store(in: &cancellables)

        $translationFontSize
            .dropFirst()
            .sink { [weak self] newValue in
                logger.info("More Menu: set translation font size \(newValue)")
                self?.fontSizePreferences.translationFontSize = newValue
            }
            .store(in: &cancellables)

        $arabicFontSize
            .dropFirst()
            .sink { [weak self] newValue in
                logger.info("More Menu: set arabic font size \(newValue)")
                self?.fontSizePreferences.arabicFontSize = newValue
            }
            .store(in: &cancellables)

        $twoPagesEnabled
            .dropFirst()
            .sink { [weak self] newValue in
                logger.info("More Menu: set two pages enabled \(newValue)")
                self?.preferences.twoPagesEnabled = newValue
            }
            .store(in: &cancellables)

        $verticalScrollingEnabled
            .dropFirst()
            .sink { [weak self] newValue in
                logger.info("More Menu: set vertical scrolling enabled \(newValue)")
                self?.preferences.verticalScrollingEnabled = newValue
            }
            .store(in: &cancellables)

        $showLinePageDividers
            .dropFirst()
            .sink { [weak self] newValue in
                logger.info("More Menu: set line page dividers visible \(newValue)")
                self?.preferences.showLinePageDividers = newValue
            }
            .store(in: &cancellables)

        $showLinePageSidelines
            .dropFirst()
            .sink { [weak self] newValue in
                logger.info("More Menu: set line page sidelines visible \(newValue)")
                self?.preferences.showLinePageSidelines = newValue
            }
            .store(in: &cancellables)

        $showArabicText
            .dropFirst()
            .sink { [weak self] newValue in
                logger.info("More Menu: set arabic text in translation visible \(newValue)")
                self?.preferences.showArabicInTranslation = newValue
            }
            .store(in: &cancellables)

        $showFootnotes
            .dropFirst()
            .sink { [weak self] newValue in
                logger.info("More Menu: set footnotes in translation visible \(newValue)")
                self?.preferences.showFootnotesInTranslation = newValue
            }
            .store(in: &cancellables)

        $indicatorVisibility
            .dropFirst()
            .sink { [weak self] newValue in
                logger.info("More Menu: set ayah indicator visibility \(newValue)")
                self?.preferences.ayahIndicatorVisibility = newValue
            }
            .store(in: &cancellables)

        $appearanceMode
            .dropFirst()
            .sink { [weak self] newValue in
                logger.info("More Menu: set appearanceMode \(newValue)")
                self?.themeService.appearanceMode = newValue
            }
            .store(in: &cancellables)
    }

    // MARK: Public

    @Published var mode: QuranMode {
        didSet {
            if mode == .translation {
                wordPointerEnabled = false
            }
        }
    }

    // MARK: Internal

    weak var listener: MoreMenuListener?

    var state: MoreMenuControlsState

    @Published var wordPointerEnabled: Bool
    @Published var wordPointerType: WordTextType
    @Published var translationFontSize: FontSize
    @Published var arabicFontSize: FontSize

    @Published var twoPagesEnabled: Bool
    @Published var verticalScrollingEnabled: Bool
    @Published var showLinePageDividers: Bool
    @Published var showLinePageSidelines: Bool
    @Published var showArabicText: Bool
    @Published var showFootnotes: Bool
    @Published var indicatorVisibility: AyahIndicatorVisibility

    @Published var appearanceMode: AppearanceMode

    /// Whether the menu can open help: on a Quran page, not in the sheet of one ayah's translation.
    var canOpenHelp: Bool {
        model.openHelp != nil
    }

    /// The Help row: the page with the numbered picture of a Quran page, which leads to every reader topic.
    func openPageHelp() {
        openHelp(.buttonsOnAPage)
    }

    /// The line in Themes & Settings that says where text size is.
    func openTextSizeHelp() {
        openHelp(.textSize)
    }

    func selectTranslations() {
        logger.info("More Menu: translations selections tapped")
        listener?.onTranslationsSelectionsTapped()
    }

    // MARK: Private

    private let model: MoreMenuModel
    private let themeService = ThemeService.shared
    private let wordTextPreferences = WordTextPreferences.shared
    private let preferences = QuranContentStatePreferences.shared
    private let fontSizePreferences = FontSizePreferences.shared

    private var cancellables: Set<AnyCancellable> = []

    private func openHelp(_ topic: HelpTopic) {
        logger.info("More Menu: open help \(topic.rawValue)")
        model.openHelp?(topic)
    }
}
