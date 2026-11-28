#if QURAN_SYNC
import AnnotationsService
import NoorUI
import QuranAnnotations
import QuranKit
import ReadingService
import Utilities

struct AyahSetHeader: Equatable {
    let text: String
    let image: NoorSystemImage
}

struct AyahSetContent {
    let title: String
    let header: AyahSetHeader?
    let ayahs: [AyahNumber]
    let highlightColor: HighlightColor?
    let canRename: Bool
    let canDelete: Bool
}

@MainActor
protocol AyahSetDataSource {
    /// The content shown until `contentSequence()` emits.
    var initialContent: AyahSetContent { get }

    /// Emits the latest content after every change, and `nil` once the set no longer exists.
    func contentSequence() -> AnyAsyncSequence<AyahSetContent?>
    func removeAyahs(_ ayahs: [AyahNumber]) async throws
    /// Removes every ayah, including any added since the content was read.
    func removeAllAyahs() async throws
}

@MainActor
protocol ManageableAyahSetDataSource: AyahSetDataSource {
    func rename(to name: String) async throws
    func delete() async throws
}

struct BookmarkCollectionAyahSetDataSource: ManageableAyahSetDataSource {
    init(collection: AyahBookmarkCollection, service: AyahBookmarkCollectionService) {
        collectionID = collection.id
        initialContent = Self.content(collection)
        self.service = service
    }

    let initialContent: AyahSetContent

    /// Emits `nil` once the collection is gone, such as when another device deletes it or signing out
    /// replaces every collection.
    func contentSequence() -> AnyAsyncSequence<AyahSetContent?> {
        let collectionID = collectionID
        return .init(
            readingPreferences.readings()
                .flatMapLatest { [service] reading in
                    service.collectionsSequence(quran: reading.quran)
                }
                .map { collections -> AyahSetContent? in
                    collections.first { $0.id == collectionID }.map(Self.content)
                }
        )
    }

    func removeAyahs(_ ayahs: [AyahNumber]) async throws {
        try await service.removeAyahs(ayahs, fromCollectionWithID: collectionID)
    }

    func removeAllAyahs() async throws {
        try await service.removeAllAyahs(fromCollectionWithID: collectionID)
    }

    func rename(to name: String) async throws {
        try await service.renameCollection(id: collectionID, to: name)
    }

    func delete() async throws {
        try await service.removeCollection(id: collectionID)
    }

    private let collectionID: String
    private let service: AyahBookmarkCollectionService
    private let readingPreferences = ReadingPreferences.shared

    private nonisolated static func content(_ collection: AyahBookmarkCollection) -> AyahSetContent {
        AyahSetContent(
            title: collection.displayName,
            header: collection.ayahsHeader.map { AyahSetHeader(text: $0, image: collection.displayImage) },
            ayahs: collection.bookmarks.map(\.ayah),
            highlightColor: nil,
            canRename: collection.canRename,
            canDelete: collection.canDelete
        )
    }
}

struct HighlightAyahSetDataSource: AyahSetDataSource {
    init(
        color: HighlightColor,
        initialAyahs: [AyahNumber],
        service: MobileSyncAyahHighlightService
    ) {
        self.color = color
        initialContent = Self.content(color: color, ayahs: initialAyahs)
        self.service = service
    }

    let initialContent: AyahSetContent

    func contentSequence() -> AnyAsyncSequence<AyahSetContent?> {
        let color = color
        return .init(
            readingPreferences.readings()
                .flatMapLatest { [service] reading in
                    service.highlightsSequence(quran: reading.quran)
                }
                .map { highlights -> AyahSetContent? in
                    let ayahs = highlights
                        .filter { $0.value == color }
                        .map(\.key)
                    return Self.content(color: color, ayahs: ayahs)
                }
        )
    }

    func removeAyahs(_ ayahs: [AyahNumber]) async throws {
        try await service.removeHighlight(for: ayahs)
    }

    func removeAllAyahs() async throws {
        try await service.removeAllHighlights(color)
    }

    private let color: HighlightColor
    private let service: MobileSyncAyahHighlightService
    private let readingPreferences = ReadingPreferences.shared

    private nonisolated static func content(color: HighlightColor, ayahs: [AyahNumber]) -> AyahSetContent {
        AyahSetContent(
            title: color.localizedName,
            header: nil,
            ayahs: ayahs.sorted(),
            highlightColor: color,
            canRename: false,
            canDelete: false
        )
    }
}
#endif
