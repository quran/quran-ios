//
//  BookmarkAyahsViewModel.swift
//

import AnnotationsService
import Combine
import FeaturesSupport
import Foundation
import NoorUI
import QuranAnnotations
import QuranKit
import VLogging

@MainActor
final class BookmarkAyahsViewModel: ObservableObject {
    enum CollectionSelection: Equatable {
        case unselected
        case mixed
        case selected
    }

    // MARK: Lifecycle

    init(
        verses: [AyahNumber],
        collections: [AyahBookmarkCollection],
        ayahBookmarkCollectionService: AyahBookmarkCollectionService,
        signInNudge: SyncSignInNudge
    ) {
        self.verses = Self.unique(verses)
        self.ayahBookmarkCollectionService = ayahBookmarkCollectionService
        isCollectionsIntroVisible = !preferences.isCollectionsIntroRetired
        self.signInNudge = signInNudge
        updateCollections(collections)
    }

    // MARK: Internal

    @Published private(set) var collections: [AyahBookmarkCollection] = []
    @Published private(set) var collectionSelections: [String: CollectionSelection] = [:]
    @Published private(set) var updatingCollectionIDs: Set<String> = []
    @Published private(set) var isCollectionsIntroVisible: Bool
    @Published var error: Error?
    @Published var nameAlert: CollectionNameAlert = .hidden
    @Published var newCollectionName = ""
    @Published var searchTerm = ""

    /// Clears and closes the search field.
    var endSearch: () -> Void = {}

    let verses: [AyahNumber]

    var displayedCollections: [AyahBookmarkCollection] {
        BookmarkCollectionsViewModel.displayedCollections(from: collections)
    }

    /// The search term without surrounding whitespace, as a keyboard suggestion adds a trailing space.
    var trimmedSearchTerm: String {
        searchTerm.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var isSearching: Bool {
        !trimmedSearchTerm.isEmpty
    }

    /// The displayed collections that match the search, or all of them when there is none.
    var filteredCollections: [AyahBookmarkCollection] {
        let term = trimmedSearchTerm
        guard !term.isEmpty else {
            return displayedCollections
        }
        return displayedCollections.filter { $0.displayName.localizedStandardContains(term) }
    }

    func start() async {
        await observeCollections()
    }

    func dismissCollectionsIntro() {
        isCollectionsIntroVisible = false
        retireCollectionsIntro()
    }

    func collectionSelection(for collection: AyahBookmarkCollection) -> CollectionSelection {
        collectionSelections[collection.id] ?? .unselected
    }

    func toggleCollection(_ collection: AyahBookmarkCollection) async {
        let id = collection.id
        guard !updatingCollectionIDs.contains(id) else {
            return
        }

        let previousSelection = collectionSelection(for: collection)
        let selection: CollectionSelection = switch previousSelection {
        case .selected:
            .unselected
        case .mixed, .unselected:
            .selected
        }
        await updateMembership(ofCollectionWithID: id, to: selection, from: previousSelection)
    }

    func isUpdatingCollection(_ collection: AyahBookmarkCollection) -> Bool {
        updatingCollectionIDs.contains(collection.id)
    }

    func presentAddCollection() {
        newCollectionName = ""
        nameAlert = .editing
    }

    /// Creates the collection and adds the sheet's ayahs to it.
    /// - Returns: The sign-in reminder to show after the collection is created and filled.
    func createPendingCollection() async -> Toast? {
        let name = newCollectionName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else {
            return nil
        }

        let initialSearchTerm = searchTerm
        let id: String
        do {
            id = try await ayahBookmarkCollectionService.createCollection(named: name)
        } catch {
            if let nameError = CollectionNameError(error) {
                logger.info("Quran Sync: bookmark collection name rejected. \(nameError.logDescription)")
                nameAlert = .rejected(nameError)
            } else {
                logger.error("Quran Sync: failed to create bookmark collection: \(error)")
                self.error = error
            }
            return nil
        }

        newCollectionName = ""
        nameAlert = .hidden
        // The new collection may not match the search, unless it's one typed since.
        if searchTerm == initialSearchTerm {
            searchTerm = ""
            endSearch()
        }
        retireCollectionsIntro()
        guard await addVerses(toNewCollectionWithID: id) else {
            return nil
        }
        return await signInNudge.toast(after: .collection)
    }

    // MARK: Private

    private let ayahBookmarkCollectionService: AyahBookmarkCollectionService
    private let signInNudge: SyncSignInNudge
    private let preferences = BookmarksPreferences.shared

    /// Persists only; the intro stays until the sheet closes so rows don't shift under the finger.
    private func retireCollectionsIntro() {
        guard !preferences.isCollectionsIntroRetired else { return }
        preferences.isCollectionsIntroRetired = true
    }

    private func addVerses(toNewCollectionWithID id: String) async -> Bool {
        guard !verses.isEmpty else {
            return true
        }
        return await updateMembership(ofCollectionWithID: id, to: .selected, from: .unselected)
    }

    /// Shows `selection` while the ayahs are written, and restores `previousSelection` if the write fails.
    @discardableResult
    private func updateMembership(
        ofCollectionWithID id: String,
        to selection: CollectionSelection,
        from previousSelection: CollectionSelection
    ) async -> Bool {
        collectionSelections[id] = selection
        updatingCollectionIDs.insert(id)
        defer { updatingCollectionIDs.remove(id) }

        do {
            switch selection {
            case .mixed:
                return false
            case .selected:
                try await ayahBookmarkCollectionService.addAyahs(verses, toCollectionWithID: id)
            case .unselected:
                try await ayahBookmarkCollectionService.removeAyahs(verses, fromCollectionWithID: id)
            }
            logger.info("Quran Sync: updated bookmark collection membership for \(verses.count) ayah(s)")
            retireCollectionsIntro()
            return true
        } catch is CancellationError {
            collectionSelections[id] = previousSelection
            return false
        } catch {
            logger.error("Bookmarks: failed to update collection: \(error)")
            collectionSelections[id] = previousSelection
            self.error = error
            return false
        }
    }

    private func updateCollections(_ collections: [AyahBookmarkCollection]) {
        let collections = BookmarkCollectionsViewModel.sorted(collections)
        self.collections = collections

        let displayedCollections = BookmarkCollectionsViewModel.displayedCollections(from: collections)
        let displayedCollectionIDs = Set(displayedCollections.map(\.id))
        collectionSelections = collectionSelections.filter { displayedCollectionIDs.contains($0.key) }

        for collection in displayedCollections {
            let id = collection.id
            if !updatingCollectionIDs.contains(id) {
                collectionSelections[id] = Self.collectionSelection(for: verses, in: collection)
            }
        }
    }

    private func observeCollections() async {
        guard let quran = verses.first?.quran else {
            return
        }
        do {
            for try await collections in ayahBookmarkCollectionService.collectionsSequence(quran: quran) {
                updateCollections(collections)
            }
        } catch {
            guard !Task.isCancelled else { return }
            logger.error("Quran Sync: failed to observe collections in bookmark editor: \(error)")
            self.error = error
        }
    }

    private static func collectionSelection(
        for verses: [AyahNumber],
        in collection: AyahBookmarkCollection
    ) -> CollectionSelection {
        let selectedVerses = Set(verses)
        let bookmarkedVerses = Set(collection.bookmarks.map(\.ayah))
        let intersectionCount = selectedVerses.intersection(bookmarkedVerses).count

        if intersectionCount == 0 {
            return .unselected
        }
        if intersectionCount == selectedVerses.count {
            return .selected
        }
        return .mixed
    }

    private static func unique(_ verses: [AyahNumber]) -> [AyahNumber] {
        var seen = Set<AyahNumber>()
        return verses.filter { seen.insert($0).inserted }
    }
}
