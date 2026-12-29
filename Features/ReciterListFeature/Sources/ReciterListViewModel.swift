//
//  ReciterListViewModel.swift
//
//
//  Created by Mohamed Afifi on 2023-07-25.
//

import Combine
import HelpFeature
import QuranAudio
import ReciterService
import VLogging

@MainActor
public protocol ReciterListListener: AnyObject {
    func onSelectedReciterChanged(to reciter: Reciter)
}

@MainActor
final class ReciterListViewModel: ObservableObject {
    // MARK: Lifecycle

    /// - Parameter currentReciter: The reciter to tick, or `nil` to tick the saved one.
    init(standalone: Bool, currentReciter: Reciter?, reciterRetriever: ReciterDataRetriever) {
        self.standalone = standalone
        self.currentReciter = currentReciter
        self.reciterRetriever = reciterRetriever
    }

    // MARK: Internal

    let standalone: Bool
    weak var listener: ReciterListListener?
    /// Opens a help page over the list. The builder sets it, since the page opens over the list's screen.
    var openHelp: ((HelpTopic) -> Void)?

    /// Whether the list ends with the line for someone who can't find their reciter.
    var canOpenHelp: Bool {
        openHelp != nil
    }

    @Published var recentReciters: [Reciter] = []
    @Published var downloadedReciters: [Reciter] = []
    @Published var englishReciters: [Reciter] = []
    @Published var arabicReciters: [Reciter] = []

    @Published var selectedReciter: Reciter?

    func start() async {
        logger.info("Reciters: loading reciters")

        let allReciters = await reciterRetriever.getReciters()
        logger.info("Reciters: reciters loaded")

        recentReciters = recentRecitersService.recentReciters(allReciters)
        downloadedReciters = downloadedRecitersService.downloadedReciters(allReciters)

        englishReciters = allReciters.filter { $0.category != .arabic }
        arabicReciters = allReciters.filter { $0.category == .arabic }

        let selectedReciterId = currentReciter?.id ?? preferences.lastSelectedReciterId
        selectedReciter = allReciters.first { $0.id == selectedReciterId }
    }

    /// The line at the end of the list: the help page says to look under the first name, then how to ask for
    /// a reciter.
    func openMissingReciterHelp() {
        logger.info("Reciters: open help about a missing reciter")
        openHelp?(.requestReciterOrTranslation)
    }

    func selectReciter(_ reciter: Reciter) {
        listener?.onSelectedReciterChanged(to: reciter)
    }

    // MARK: Private

    private let currentReciter: Reciter?
    private let reciterRetriever: ReciterDataRetriever
    private let recentRecitersService = RecentRecitersService()
    private let downloadedRecitersService = DownloadedRecitersService()
    private let preferences = ReciterPreferences.shared
}
