//
//  SearchViewModel.swift
//
//
//  Created by Mohamed Afifi on 2023-07-17.
//

import Analytics
import Combine
import Dispatch
import NoorUI
import QuranKit
import QuranText
import QuranTextKit
import ReadingService
import TranslationService
import VLogging

@MainActor
final class SearchViewModel: ObservableObject {
    // MARK: Lifecycle

    init(
        analytics: AnalyticsLibrary,
        searchService: CompositeSearcher,
        navigateTo: @escaping (AyahNumber) -> Void
    ) {
        self.analytics = analytics
        self.searchService = searchService
        reading = ReadingPreferences.shared.reading
        self.navigateTo = navigateTo
        readingPreferences.$reading
            .assign(to: &$reading)
        // Not in `start()`, which is cancelled while the screen is hidden.
        $reading
            .removeDuplicates()
            .dropFirst()
            .sink { [weak self] _ in self?.reset() }
            .store(in: &cancellables)
    }

    // MARK: Internal

    @Published var error: Error? = nil

    @Published var searchState = SearchState.searching

    @Published var searchTerm = ""
    @Published var autocompletions: [SearchText] = []
    @Published var recents: [String] = []

    @Published var reading: Reading

    @Published var uiState = SearchUIState.entry {
        didSet {
            // Debug only: search text must not reach Crashlytics, which receives info and above.
            logger.debug("[Search] New UI state: \(uiState)")
        }
    }

    var populars: [String] { recentsService.popularTerms }

    func start() async {
        async let autocomplete: () = observeSearchTermChanges()
        async let recents: () = observeRecentSearchItemsChanges()
        async let search: () = observeSearchChanges()
        async let prepareSearch: () = searchService.prepareSearch()
        _ = await [autocomplete, recents, search, prepareSearch]
    }

    func select(searchResult: SearchResult, source: SearchResults.Source) {
        logger.info("Search: search result selected at \(searchResult.ayah.nonLocalizedDescription), source: \(source.name)")
        // Debug only: search text must not reach Crashlytics, which receives info and above.
        logger.debug("Search: selected search result '\(searchResult)'")
        // show translation if not an active translation
        switch source {
        case .quran: break
        case .translation(let translation):
            contentStatePreferences.quranMode = .translation
            var translationIds = selectedTranslationsPreferences.selectedTranslationIds
            if !translationIds.contains(translation.id) {
                translationIds.append(translation.id)
                selectedTranslationsPreferences.selectedTranslationIds = translationIds
            }
        }

        // navigate to the selected page
        analytics.openingQuran(from: .searchResults)
        navigateTo(searchResult.ayah)
    }

    func reset() {
        uiState = .entry
        searchTerm = ""
        autocompletions = []
    }

    func autocomplete(_ term: String) {
        if searchTerm != term {
            uiState = .entry
            searchTerm = term
        }
    }

    func searchForUserTypedTerm() {
        search(for: searchTerm)
    }

    func search(for term: String) {
        if lastSearchFailed {
            // Lets the same term be searched for again.
            searchResultsTerm = nil
        }
        searchTerm = term
        uiState = .search(term)
    }

    // MARK: Private

    private let analytics: AnalyticsLibrary
    private let searchService: CompositeSearcher
    private let navigateTo: (AyahNumber) -> Void

    private let recentsService = SearchRecentsService.shared
    private let readingPreferences = ReadingPreferences.shared
    private let contentStatePreferences = QuranContentStatePreferences.shared
    private let selectedTranslationsPreferences = SelectedTranslationsPreferences.shared

    private var cancellables: Set<AnyCancellable> = []
    // `start()` reruns whenever the view reappears, and observation replays current values.
    private var searchResultsTerm: String?
    private var lastSearchFailed = false

    private func search(for term: String) async throws -> [SearchResults] {
        searchState = .searching
        let quran = reading.quran
        let results = try await searchService.search(for: term, quran: quran)

        analytics.searching(results: results)
        recentsService.addToRecents(term)

        return results
    }

    private func observeSearchChanges() async {
        let states = $uiState.values()
        for await state in states {
            switch state {
            case .entry:
                searchResultsTerm = nil
            case .search(let term):
                if searchResultsTerm == term {
                    continue
                }
                searchState = .searching
                let result = await Result(catching: { try await search(for: term) })
                if Task.isCancelled {
                    return
                }
                if searchTerm == term {
                    switch result {
                    case .success(let results):
                        searchResultsTerm = term
                        lastSearchFailed = false
                        searchState = .searchResult(results)
                    case .failure(let error):
                        searchResultsTerm = term
                        lastSearchFailed = true
                        self.error = error
                        searchState = .searchResult([])
                    }
                }
            }
        }
    }

    private func observeRecentSearchItemsChanges() async {
        let recentsSequence = recentsService.$recentSearchItems
            .prepend(recentsService.recentSearchItems)
            .values()
        for await recents in recentsSequence {
            self.recents = recents
        }
    }

    private func observeSearchTermChanges() async {
        let searchTermSequence = $searchTerm
            .dropFirst() // Drop initial empty value.
            .throttle(for: .milliseconds(300), scheduler: DispatchQueue.main, latest: true)
            .values()
        for await term in searchTermSequence {
            // Debug only: search text must not reach Crashlytics, which receives info and above.
            logger.debug("[Search] Autocomplete requested for \(term)")
            let autocompletions = await autocomplete(term)
            if searchTerm == term {
                self.autocompletions = autocompletions
            }
        }
    }

    private func autocomplete(_ term: String) async -> [SearchText] {
        let quran = reading.quran
        return await searchService.autocomplete(term: term, quran: quran)
    }
}

private extension AnalyticsLibrary {
    /// Logs only result counts and sources; the search term must not leave the device.
    func searching(results: [SearchResults]) {
        logEvent("SearchSections", value: results.count.description)
        for result in results {
            logEvent("SearchSource", value: result.source.name)
            logEvent("SearchResultsCount", value: result.items.count.description)
        }
    }
}
