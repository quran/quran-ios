//
//  BookmarkCollectionsViewModel.swift
//

import Analytics
import AnnotationsService
import AuthenticationClient
import Combine
import FeaturesSupport
import Foundation
import HelpFeature
import LegacyDataMigration
import MobileCore
import NoorUI
import QuranAnnotations
import QuranKit
import ReadingBookmarkMenuFeature
import ReadingService
import SwiftUI
import UIKit
import Utilities
import VLogging

@MainActor
final class BookmarkCollectionsViewModel: ObservableObject {
    // MARK: Lifecycle

    init(
        authenticationClient: any AuthenticationClient,
        quranDataService: MobileSyncDataService,
        ayahBookmarkCollectionService: AyahBookmarkCollectionService,
        ayahHighlightService: MobileSyncAyahHighlightService,
        readingBookmarkService: MobileSyncReadingBookmarkService,
        likelyReadingBookmark: LikelyReadingBookmark,
        addReadingBookmarkBuilder: AddReadingBookmarkBuilder,
        ayahSetBuilder: AyahSetBuilder,
        signInNudge: SyncSignInNudge,
        analytics: AnalyticsLibrary,
        navigationController: UINavigationController,
        navigateToReadingBookmark: @escaping (PlacedReadingBookmark) -> Void,
        openHelp: @escaping (HelpTopic) -> Void
    ) {
        self.authenticationClient = authenticationClient
        self.quranDataService = quranDataService
        self.ayahBookmarkCollectionService = ayahBookmarkCollectionService
        self.ayahHighlightService = ayahHighlightService
        self.readingBookmarkService = readingBookmarkService
        self.likelyReadingBookmark = likelyReadingBookmark
        self.addReadingBookmarkBuilder = addReadingBookmarkBuilder
        self.ayahSetBuilder = ayahSetBuilder
        self.signInNudge = signInNudge
        self.analytics = analytics
        self.navigationController = navigationController
        self.navigateToReadingBookmark = navigateToReadingBookmark
        self.openHelp = openHelp
        hadLegacyPageBookmarks = legacyImportPreferences.hadPageBookmarks
        isOldPageBookmarksTipDismissed = bookmarksPreferences.isOldPageBookmarksTipDismissed
        // Follow sign-in and sign-out elsewhere, such as in Settings.
        authenticationClient.authenticationStateChanges
            .map { $0 == .authenticated }
            .receive(on: DispatchQueue.main)
            .assign(to: &$isAuthenticated)
        // A late CloudKit arrival can bring 3.0 page bookmarks after Bookmarks appears.
        legacyImportPreferences.$hadPageBookmarks
            .receive(on: DispatchQueue.main)
            .assign(to: &$hadLegacyPageBookmarks)
    }

    // MARK: Internal

    @Published var collections: [AyahBookmarkCollection] = []
    /// The highlights with their dates, which a color's page shows and sorts by.
    @Published private(set) var highlightedAyahs: [HighlightedAyah] = []
    @Published var collectionPendingDeletion: AyahBookmarkCollection?
    /// The collection whose ayahs the Delete All confirmation is for.
    @Published var collectionPendingRemoveAll: AyahBookmarkCollection?
    /// The highlight color the Delete All confirmation is for.
    @Published var highlightColorPendingRemoveAll: HighlightColor?
    @Published var editMode: EditMode = .inactive
    @Published var error: Error?
    @Published var isAuthenticated = false
    @Published var nameAlert: CollectionNameAlert = .hidden
    @Published var newCollectionName = ""
    @Published var renameAlert: CollectionNameAlert = .hidden
    @Published var renamedCollectionName = ""
    /// Nil while they load.
    @Published private(set) var readingBookmarks: ReadingBookmarks?
    /// The reading bookmark the rename alert is for, or `nil` when it's hidden.
    @Published var renamingReadingBookmark: ReadingBookmarkSlot?
    @Published var readingBookmarkName = ""
    /// The collections and colors whose Delete All is running, so it can't start twice.
    @Published private(set) var collectionIDsRemovingAllAyahs: Set<String> = []
    @Published private(set) var colorsRemovingAllHighlights: Set<HighlightColor> = []
    @Published private(set) var hadLegacyPageBookmarks: Bool
    @Published private(set) var isOldPageBookmarksTipDismissed: Bool

    let readingBookmarkService: MobileSyncReadingBookmarkService
    let likelyReadingBookmark: LikelyReadingBookmark
    let addReadingBookmarkBuilder: AddReadingBookmarkBuilder
    let analytics: AnalyticsLibrary
    let navigateToReadingBookmark: (PlacedReadingBookmark) -> Void
    /// Opens a page of the help center over the tab.
    let openHelp: (HelpTopic) -> Void
    private(set) weak var navigationController: UINavigationController?

    /// Pull-to-refresh, when signed in. Not tied to edit mode: toggling it rebuilds the list.
    var canRefresh: Bool {
        isAuthenticated
    }

    var oldPageBookmarksCollection: AyahBookmarkCollection? {
        collections.first {
            $0.kind == .oldPageBookmarks
        }
    }

    /// The "Your page bookmarks are here" card, for upgraders whose 3.0 page bookmarks became Old Page Bookmarks.
    var showsOldPageBookmarksTip: Bool {
        guard let oldPageBookmarksCollection, !oldPageBookmarksCollection.bookmarks.isEmpty else {
            return false
        }
        // Android names a collection Old Page Bookmarks too, so only a 3.0 import shows the card.
        return hadLegacyPageBookmarks && !isOldPageBookmarksTipDismissed && !editMode.isEditing
    }

    /// The page the tab's Help button opens. Someone whose 3.0 page bookmarks or highlights were imported
    /// on this device gets what changed in 3.1; everyone else gets which kind of bookmark to use, since a page
    /// that starts with 3.0 says nothing to them.
    var helpTopic: HelpTopic {
        legacyImportPreferences.hadPageBookmarks || legacyImportPreferences.hadHighlights
            ? .bookmarksIn3_1
            : .bookmarkHighlightCollectionOrNote
    }

    var highlights: [AyahNumber: HighlightColor] {
        Dictionary(highlightedAyahs.map { ($0.ayah, $0.color) }, uniquingKeysWith: { $1 })
    }

    var displayedCollections: [AyahBookmarkCollection] {
        Self.displayedCollections(from: collections)
    }

    /// False until the collections, highlights and reading bookmarks have each arrived or failed.
    var hasLoaded: Bool {
        loadingSources.isEmpty
    }

    /// The ayahs saved across the displayed collections.
    var savedAyahCount: Int {
        displayedCollections.reduce(0) { $0 + $1.bookmarks.count }
    }

    var deletableCollections: [AyahBookmarkCollection] {
        Self.deletableCollections(from: collections)
    }

    var hasDeletableItems: Bool {
        !deletableCollections.isEmpty || readingBookmarks?.enabled.contains(where: \.isInUse) == true
    }

    /// Long-press menus are off in Edit mode, which has its own delete.
    var isItemMenuEnabled: Bool {
        !editMode.isEditing
    }

    /// Read-only collections can't be deleted, so their menu empties them instead, unless that's already running.
    func canRemoveAllAyahs(from collection: AyahBookmarkCollection) -> Bool {
        collection.canRemoveAllAyahs && !collectionIDsRemovingAllAyahs.contains(collection.id)
    }

    func canRemoveAllHighlights(_ color: HighlightColor) -> Bool {
        !colorsRemovingAllHighlights.contains(color)
    }

    static func sorted(_ collections: [AyahBookmarkCollection]) -> [AyahBookmarkCollection] {
        collections.sorted { lhs, rhs in
            lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
        }
    }

    static func deletableCollections(from collections: [AyahBookmarkCollection]) -> [AyahBookmarkCollection] {
        let deletableCollections = collections.filter(\.canDelete)
        let oldPageBookmarks = deletableCollections.filter { $0.kind == .oldPageBookmarks }
        let remainingCollections = deletableCollections.filter { $0.kind != .oldPageBookmarks }
        return oldPageBookmarks + remainingCollections
    }

    static func displayedCollections(from collections: [AyahBookmarkCollection]) -> [AyahBookmarkCollection] {
        collections
            .sorted { lhs, rhs in
                let lhsIndex = displayedCollectionSortIndex(lhs)
                let rhsIndex = displayedCollectionSortIndex(rhs)
                if lhsIndex != rhsIndex {
                    return lhsIndex < rhsIndex
                }
                return lhs.displayName.localizedCaseInsensitiveCompare(rhs.displayName) == .orderedAscending
            }
    }

    func start() async {
        async let observeCollections: Void = observeCollections()
        async let observeHighlights: Void = observeHighlights()
        async let observeReadingBookmark: Void = observeReadingBookmark()
        isAuthenticated = await authenticationClient.safelyRestoreState() == .authenticated
        logger.info("Quran Sync: restored authentication from Bookmarks. Authenticated: \(isAuthenticated)")
        _ = await (observeCollections, observeHighlights, observeReadingBookmark)
    }

    /// Waits for a sync; failures are only logged, as Settings › Sync shows them.
    /// - Returns: `nil` when signed out or it stopped waiting.
    @discardableResult
    func refresh() async -> MobileSyncNowResult? {
        guard isAuthenticated else {
            return nil
        }
        logger.info("Quran Sync: userRequestedRefresh from Bookmarks")
        do {
            let result = try await quranDataService.syncNow()
            logger.info("Quran Sync: refresh from Bookmarks finished. \(result)")
            return result
        } catch is CancellationError {
            logger.info("Quran Sync: stopped waiting for the refresh from Bookmarks; the sync goes on")
        } catch {
            logger.error("Quran Sync: refresh from Bookmarks failed: \(error)")
        }
        return nil
    }

    func presentAddCollection() {
        newCollectionName = ""
        nameAlert = .editing
    }

    /// - Returns: The sign-in reminder to show after the collection is created.
    func createPendingCollection() async -> Toast? {
        let name = newCollectionName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else {
            return nil
        }

        do {
            _ = try await ayahBookmarkCollectionService.createCollection(named: name)
            nameAlert = .hidden
            return await signInNudge.toast(after: .collection)
        } catch {
            if let nameError = CollectionNameError(error) {
                logger.info("Quran Sync: bookmark collection name rejected. \(nameError.logDescription)")
                nameAlert = .rejected(nameError)
            } else {
                logger.error("Quran Sync: failed to create bookmark collection: \(error)")
                self.error = error
            }
        }
        return nil
    }

    func requestDeleteCollection(_ collection: AyahBookmarkCollection) async {
        guard collection.canDelete else {
            return
        }
        guard !collection.bookmarks.isEmpty else {
            await deleteCollection(collection)
            return
        }
        collectionPendingDeletion = collection
    }

    func deleteCollection(_ collection: AyahBookmarkCollection) async {
        guard collection.canDelete else {
            return
        }
        do {
            try await ayahBookmarkCollectionService.removeCollection(id: collection.id)
        } catch {
            logger.error("Quran Sync: failed to remove bookmark collection: \(error)")
            self.error = error
        }
    }

    func presentRenameCollection(_ collection: AyahBookmarkCollection) {
        guard collection.canRename else {
            return
        }
        renamingCollection = collection
        renamedCollectionName = collection.displayName
        renameAlert = .editing
    }

    func renamePendingCollection() async {
        guard let collection = renamingCollection else {
            return
        }
        let name = renamedCollectionName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else {
            return
        }
        // The field starts with the displayed name, which is localized for Old Page Bookmarks: writing it back
        // unchanged would turn that collection into a user collection.
        guard name != collection.displayName else {
            renameAlert = .hidden
            renamingCollection = nil
            return
        }

        do {
            try await ayahBookmarkCollectionService.renameCollection(id: collection.id, to: name)
            renameAlert = .hidden
            renamingCollection = nil
        } catch {
            if let nameError = CollectionNameError(error) {
                logger.info("Quran Sync: bookmark collection name rejected. \(nameError.logDescription)")
                renameAlert = .rejected(nameError)
            } else {
                logger.error("Quran Sync: failed to rename bookmark collection: \(error)")
                self.error = error
            }
        }
    }

    func requestRemoveAllAyahs(from collection: AyahBookmarkCollection) {
        collectionPendingRemoveAll = collection
    }

    /// Removes the collection's ayahs but keeps the collection.
    func removeAllAyahs(from collection: AyahBookmarkCollection) async {
        guard collectionIDsRemovingAllAyahs.insert(collection.id).inserted else {
            return
        }
        defer { collectionIDsRemovingAllAyahs.remove(collection.id) }
        logger.info("Quran Sync: remove all ayahs from bookmark collection")
        do {
            try await ayahBookmarkCollectionService.removeAllAyahs(fromCollectionWithID: collection.id)
        } catch {
            logger.error("Quran Sync: failed to remove all ayahs from bookmark collection: \(error)")
            self.error = error
        }
    }

    func requestRemoveAllHighlights(_ color: HighlightColor) {
        highlightColorPendingRemoveAll = color
    }

    func removeAllHighlights(_ color: HighlightColor) async {
        guard colorsRemovingAllHighlights.insert(color).inserted else {
            return
        }
        defer { colorsRemovingAllHighlights.remove(color) }
        logger.info("Quran Sync: remove all \(color) highlights")
        do {
            try await ayahHighlightService.removeAllHighlights(color)
        } catch {
            logger.error("Quran Sync: failed to remove all highlights: \(error)")
            self.error = error
        }
    }

    func showCollection(_ collection: AyahBookmarkCollection) {
        navigationController?.pushViewController(
            ayahSetBuilder.buildCollection(
                collection,
                collectionDeleted: { [weak navigationController] in
                    navigationController?.popViewController(animated: true)
                }
            ),
            animated: true
        )
    }

    /// Opens Old Page Bookmarks and retires the card.
    func openOldPageBookmarks() {
        guard let oldPageBookmarksCollection else {
            return
        }
        dismissOldPageBookmarksTip()
        showCollection(oldPageBookmarksCollection)
    }

    func dismissOldPageBookmarksTip() {
        bookmarksPreferences.isOldPageBookmarksTipDismissed = true
        isOldPageBookmarksTipDismissed = true
    }

    /// The tab's Help button.
    func openTabHelp() {
        let topic = helpTopic
        logger.info("Bookmarks: open help from the navigation bar. Topic: \(topic.rawValue)")
        openHelp(topic)
    }

    /// The card's "What changed" link. The card stays: it goes once its collection has been opened.
    func openWhatChanged() {
        logger.info("Bookmarks: open what changed from the old page bookmarks card")
        openHelp(.bookmarksIn3_1)
    }

    func showHighlights(_ color: HighlightColor) {
        navigationController?.pushViewController(
            ayahSetBuilder.buildHighlights(color: color, highlights: highlightedAyahs.filter { $0.color == color }),
            animated: true
        )
    }

    // MARK: Private

    private enum Source: CaseIterable {
        case collections
        case highlights
        case readingBookmarks
    }

    @Published private var loadingSources = Set(Source.allCases)

    private let authenticationClient: any AuthenticationClient
    private let quranDataService: MobileSyncDataService
    private let ayahBookmarkCollectionService: AyahBookmarkCollectionService
    private let ayahHighlightService: MobileSyncAyahHighlightService
    private let ayahSetBuilder: AyahSetBuilder
    private let signInNudge: SyncSignInNudge
    private let readingPreferences = ReadingPreferences.shared
    private let bookmarksPreferences = BookmarksPreferences.shared
    private let legacyImportPreferences = LegacyImportPreferences.shared
    /// The collection the rename alert is for.
    private var renamingCollection: AyahBookmarkCollection?

    private static func displayedCollectionSortIndex(_ collection: AyahBookmarkCollection) -> Int {
        switch collection.kind {
        case .defaultBookmarks:
            0
        case .oldPageBookmarks:
            1
        case .user:
            2
        }
    }

    private func exitEditModeIfNothingIsDeletable() {
        if !hasDeletableItems {
            editMode = .inactive
        }
    }

    private func observeHighlights() async {
        let highlightsSequence = readingPreferences.readings().flatMapLatest { [ayahHighlightService] reading in
            ayahHighlightService.highlightedAyahsSequence(quran: reading.quran)
        }
        do {
            for try await highlightedAyahs in highlightsSequence {
                self.highlightedAyahs = highlightedAyahs
                loadingSources.remove(.highlights)
            }
        } catch {
            guard !Task.isCancelled else { return }
            logger.error("Quran Sync: failed to observe highlights in Bookmarks: \(error)")
            self.error = error
            loadingSources.remove(.highlights)
        }
    }

    private func observeCollections() async {
        let collectionsSequence = readingPreferences.readings().flatMapLatest { [ayahBookmarkCollectionService] reading in
            ayahBookmarkCollectionService.collectionsSequence(quran: reading.quran)
        }
        do {
            for try await collections in collectionsSequence {
                let collections = Self.sorted(collections)
                self.collections = collections
                loadingSources.remove(.collections)
                exitEditModeIfNothingIsDeletable()
            }
        } catch {
            guard !Task.isCancelled else { return }
            logger.error("Quran Sync: failed to observe collections in Bookmarks: \(error)")
            self.error = error
            loadingSources.remove(.collections)
        }
    }

    private func observeReadingBookmark() async {
        let bookmarksSequence = readingPreferences.readings().flatMapLatest { [readingBookmarkService] reading in
            readingBookmarkService.readingBookmarksSequence(quran: reading.quran)
        }
        do {
            for try await bookmarks in bookmarksSequence {
                readingBookmarks = bookmarks
                loadingSources.remove(.readingBookmarks)
                exitEditModeIfNothingIsDeletable()
            }
        } catch {
            guard !Task.isCancelled else { return }
            logger.error("Quran Sync: failed to observe reading bookmark in Bookmarks: \(error)")
            self.error = error
            loadingSources.remove(.readingBookmarks)
        }
    }
}
