#if QURAN_SYNC
//
//  BookmarkAyahsViewModel.swift
//

import Analytics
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
    enum HighlightSelection: Equatable {
        case none
        case mixed(Set<HighlightColor>)
        case color(HighlightColor)
    }

    enum CollectionSelection: Equatable {
        case unselected
        case mixed
        case selected
    }

    // MARK: Lifecycle

    init(
        verses: [AyahNumber],
        collections: [AyahBookmarkCollection],
        highlights: [AyahNumber: HighlightColor] = [:],
        analytics: AnalyticsLibrary,
        ayahBookmarkCollectionService: AyahBookmarkCollectionService,
        ayahHighlightService: MobileSyncAyahHighlightService,
        signInNudge: SyncSignInNudge
    ) {
        self.verses = Self.unique(verses)
        self.analytics = analytics
        self.ayahBookmarkCollectionService = ayahBookmarkCollectionService
        self.ayahHighlightService = ayahHighlightService
        isCollectionsIntroVisible = !preferences.isCollectionsIntroRetired
        self.signInNudge = signInNudge
        updateCollections(collections)
        highlightSelection = Self.highlightSelection(for: self.verses, in: highlights)
    }

    // MARK: Internal

    @Published private(set) var collections: [AyahBookmarkCollection] = []
    @Published private(set) var collectionSelections: [String: CollectionSelection] = [:]
    @Published private(set) var highlightSelection: HighlightSelection = .none
    @Published private(set) var isUpdatingHighlight = false
    @Published private(set) var updatingCollectionIDs: Set<String> = []
    @Published private(set) var isCollectionsIntroVisible: Bool
    @Published var error: Error?
    @Published var nameAlert: CollectionNameAlert = .hidden
    @Published var newCollectionName = ""

    let verses: [AyahNumber]

    var displayedCollections: [AyahBookmarkCollection] {
        BookmarkCollectionsViewModel.displayedCollections(from: collections)
    }

    var selectedHighlightColor: HighlightColor? {
        guard case .color(let color) = highlightSelection else {
            return nil
        }
        return color
    }

    var partiallySelectedHighlightColors: Set<HighlightColor> {
        guard case .mixed(let colors) = highlightSelection else {
            return []
        }
        return colors
    }

    func start() async {
        async let observeCollections: Void = observeCollections()
        async let observeHighlights: Void = observeHighlights()
        _ = await (observeCollections, observeHighlights)
    }

    func dismissCollectionsIntro() {
        isCollectionsIntroVisible = false
        retireCollectionsIntro()
    }

    func selectHighlight(_ color: HighlightColor?) async {
        let selection = color.map(HighlightSelection.color) ?? .none
        guard selection != highlightSelection, !isUpdatingHighlight else {
            return
        }

        let previousSelection = highlightSelection
        highlightSelection = selection
        isUpdatingHighlight = true
        defer { isUpdatingHighlight = false }

        do {
            if let color {
                try await ayahHighlightService.setHighlight(color, for: verses)
                analytics.highlight(verses: verses)
                HighlightPreferences.shared.lastUsedHighlightColor = color
            } else {
                try await ayahHighlightService.removeHighlight(for: verses)
                analytics.unhighlight(verses: verses)
            }
            retireCollectionsIntro()
        } catch is CancellationError {
            highlightSelection = previousSelection
        } catch {
            logger.error("Bookmarks: failed to update highlight: \(error)")
            highlightSelection = previousSelection
            self.error = error
        }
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
        collectionSelections[id] = selection
        updatingCollectionIDs.insert(id)
        defer { updatingCollectionIDs.remove(id) }

        do {
            switch selection {
            case .mixed:
                return
            case .selected:
                try await ayahBookmarkCollectionService.addAyahs(verses, toCollectionWithID: id)
            case .unselected:
                try await ayahBookmarkCollectionService.removeAyahs(verses, fromCollectionWithID: id)
            }
            logger.info("Quran Sync: updated bookmark collection membership for \(verses.count) ayah(s)")
            retireCollectionsIntro()
        } catch is CancellationError {
            collectionSelections[id] = previousSelection
        } catch {
            logger.error("Bookmarks: failed to update collection: \(error)")
            collectionSelections[id] = previousSelection
            self.error = error
        }
    }

    func isUpdatingCollection(_ collection: AyahBookmarkCollection) -> Bool {
        updatingCollectionIDs.contains(collection.id)
    }

    func presentAddCollection() {
        newCollectionName = ""
        nameAlert = .editing
    }

    /// Creates the collection and adds the sheet's ayahs to it.
    /// - Returns: The sign-in reminder to show after the collection is created.
    func createPendingCollection() async -> Toast? {
        let name = newCollectionName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else {
            return nil
        }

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
        retireCollectionsIntro()
        await addVerses(toNewCollectionWithID: id)
        return await signInNudge.toast(after: .collection)
    }

    // MARK: Private

    private let ayahBookmarkCollectionService: AyahBookmarkCollectionService
    private let ayahHighlightService: MobileSyncAyahHighlightService
    private let analytics: AnalyticsLibrary
    private let signInNudge: SyncSignInNudge
    private let preferences = BookmarksPreferences.shared

    /// Persists only; the intro stays until the sheet closes so rows don't shift under the finger.
    private func retireCollectionsIntro() {
        guard !preferences.isCollectionsIntroRetired else { return }
        preferences.isCollectionsIntroRetired = true
    }

    /// Shows the new row checked while the ayahs are written, so it doesn't flash unchecked.
    private func addVerses(toNewCollectionWithID id: String) async {
        guard !verses.isEmpty else {
            return
        }

        collectionSelections[id] = .selected
        updatingCollectionIDs.insert(id)
        defer { updatingCollectionIDs.remove(id) }

        do {
            for verse in verses {
                try await ayahBookmarkCollectionService.addAyahBookmarkToCollection(collectionId: id, ayah: verse)
            }
            logger.info("Quran Sync: added \(verses.count) ayah(s) to the new bookmark collection")
        } catch {
            if let collection = collections.first(where: { $0.id == id }) {
                collectionSelections[id] = Self.collectionSelection(for: verses, in: collection)
            } else {
                collectionSelections[id] = nil
            }
            guard !(error is CancellationError) else { return }
            logger.error("Quran Sync: failed to add ayahs to the new bookmark collection: \(error)")
            self.error = error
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

    private static func highlightSelection(
        for verses: [AyahNumber],
        in highlights: [AyahNumber: HighlightColor]
    ) -> HighlightSelection {
        let colors = verses.map { highlights[$0] }

        guard let firstColor = colors.first else {
            return .none
        }
        guard colors.dropFirst().allSatisfy({ $0 == firstColor }) else {
            return .mixed(Set(colors.compactMap { $0 }))
        }
        if let firstColor {
            return .color(firstColor)
        }
        return .none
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

    private func observeHighlights() async {
        guard let quran = verses.first?.quran else {
            return
        }
        do {
            for try await highlights in ayahHighlightService.highlightsSequence(quran: quran) {
                guard !isUpdatingHighlight else { continue }
                highlightSelection = Self.highlightSelection(for: verses, in: highlights)
            }
        } catch {
            guard !Task.isCancelled else { return }
            logger.error("Quran Sync: failed to observe highlights in bookmark editor: \(error)")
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
#endif
