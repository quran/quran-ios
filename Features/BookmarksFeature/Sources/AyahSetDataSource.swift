#if QURAN_SYNC
import AnnotationsService
import Foundation
import NoorUI
import QuranAnnotations
import QuranKit
import ReadingService
import Utilities

struct AyahSetHeader: Equatable {
    let text: String
    let image: NoorSystemImage
}

/// An ayah on an ayah set's page.
struct AyahSetEntry: Hashable, Identifiable {
    let ayah: AyahNumber
    /// When the ayah was last highlighted, shown under its row. `nil` on collection pages: MobileSync gives the
    /// bookmark's own creation date, not when the ayah joined the collection.
    let date: Date?

    var id: AyahNumber { ayah }
}

struct AyahSetContent {
    let title: String
    let header: AyahSetHeader?
    /// The ayahs, most recently highlighted or added first.
    let entries: [AyahSetEntry]
    let highlightColor: HighlightColor?
    let canRename: Bool
    let canDelete: Bool

    var ayahs: [AyahNumber] { entries.map(\.ayah) }
}

@MainActor
protocol AyahSetDataSource {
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
            // MobileSync lists a collection's ayahs most recently added first.
            entries: collection.bookmarks.map { AyahSetEntry(ayah: $0.ayah, date: nil) },
            highlightColor: nil,
            canRename: collection.canRename,
            canDelete: collection.canDelete
        )
    }
}

struct HighlightAyahSetDataSource: AyahSetDataSource {
    init(
        color: HighlightColor,
        initialHighlights: [HighlightedAyah],
        service: MobileSyncAyahHighlightService
    ) {
        self.color = color
        initialContent = Self.content(color: color, highlights: initialHighlights)
        self.service = service
    }

    let initialContent: AyahSetContent

    func contentSequence() -> AnyAsyncSequence<AyahSetContent?> {
        let color = color
        return .init(
            readingPreferences.readings()
                .flatMapLatest { [service] reading in
                    service.highlightedAyahsSequence(quran: reading.quran)
                }
                .map { highlights -> AyahSetContent? in
                    Self.content(color: color, highlights: highlights)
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

    private nonisolated static func content(color: HighlightColor, highlights: [HighlightedAyah]) -> AyahSetContent {
        AyahSetContent(
            title: color.localizedName,
            header: nil,
            entries: highlights
                .filter { $0.color == color }
                .sorted { lhs, rhs in
                    lhs.lastUpdated == rhs.lastUpdated ? lhs.ayah < rhs.ayah : lhs.lastUpdated > rhs.lastUpdated
                }
                .map { AyahSetEntry(ayah: $0.ayah, date: $0.lastUpdated) },
            highlightColor: color,
            canRename: false,
            canDelete: false
        )
    }
}
#endif
