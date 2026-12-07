//
//  TranslationSearcher.swift
//
//
//  Created by Mohamed Afifi on 2021-11-17.
//

import QuranKit
import QuranText
import TranslationService
import VerseTextPersistence

struct TranslationSearcher: Searcher {
    // MARK: Internal

    let localTranslationRetriever: LocalTranslationsRetriever
    let versePersistenceBuilder: (Translation) -> any TranslationVerseTextPersistence

    func autocomplete(term: SearchTerm, quran: Quran) async throws -> [SearchText] {
        let translations = try await getDownloadedTranslations()
        for translation in translations {
            let persistence = versePersistenceBuilder(translation)
            let persistenceSearcher = PersistenceSearcher<String>(
                versePersistence: persistence,
                source: .translation(translation)
            )
            let results = try await persistenceSearcher.autocomplete(term: term, quran: quran)
            if !results.isEmpty {
                return results
            }
        }
        return []
    }

    func prepareSearch() async {
        // One at a time, to keep memory low.
        for translation in (try? await getDownloadedTranslations()) ?? [] {
            try? await versePersistenceBuilder(translation).prepareSearch()
        }
    }

    func search(for term: SearchTerm, quran: Quran) async throws -> [SearchResults] {
        let translations = try await getDownloadedTranslations()
        return try await withThrowingTaskGroup(of: (Int, [SearchResults]).self) { group in
            for (index, translation) in translations.enumerated() {
                let persistence = versePersistenceBuilder(translation)
                group.addTask {
                    let persistenceSearcher = PersistenceSearcher<String>(
                        versePersistence: persistence,
                        source: .translation(translation)
                    )
                    return (index, try await persistenceSearcher.search(for: term, quran: quran))
                }
            }
            var results = [[SearchResults]](repeating: [], count: translations.count)
            for try await (index, translationResults) in group {
                results[index] = translationResults
            }
            return results.flatMap { $0 }
        }
    }

    // MARK: Private

    private func getDownloadedTranslations() async throws -> [Translation] {
        let translations = try await localTranslationRetriever.getLocalTranslations()
        return translations.filter(\.isDownloaded)
    }
}
