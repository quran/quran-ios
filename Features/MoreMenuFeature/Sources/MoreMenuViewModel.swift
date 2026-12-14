//
//  MoreMenuViewModel.swift
//  Quran
//
//  Created by Afifi, Mohamed on 4/1/19.
//  Copyright © 2019 Quran.com. All rights reserved.
//

import Combine
import NoorUI
#if QURAN_SYNC
import QuranAnnotations
#endif
import QuranText
import QuranTextKit
import VLogging
import WordTextService

@MainActor
public protocol MoreMenuListener: AnyObject {
    func onTranslationsSelectionsTapped()
    func onIsWordPointerActiveUpdated(to isWordPointerActive: Bool)
    #if QURAN_SYNC
    /// The reading bookmarks row was tapped; the menu is still showing.
    func onReadingBookmarksTapped()
    #endif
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
        #if QURAN_SYNC
        indicatorVisibility = preferences.ayahIndicatorVisibility
        #endif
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

        #if QURAN_SYNC
        $indicatorVisibility
            .dropFirst()
            .sink { [weak self] newValue in
                logger.info("More Menu: set ayah indicator visibility \(newValue)")
                self?.preferences.ayahIndicatorVisibility = newValue
            }
            .store(in: &cancellables)
        #endif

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
    #if QURAN_SYNC
    @Published var indicatorVisibility: AyahIndicatorVisibility
    #endif

    @Published var appearanceMode: AppearanceMode

    #if QURAN_SYNC
    /// The reading bookmarks placed anywhere, whose ribbons fill in the first row, or nil when the menu has no row.
    var readingBookmarkPlacedSlots: Set<ReadingBookmarkSlot>? {
        model.readingBookmarkPlacedSlots
    }

    func showReadingBookmarks() {
        logger.info("More Menu: reading bookmarks tapped")
        listener?.onReadingBookmarksTapped()
    }
    #endif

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
}
