import AnnotationsService
import Combine
import Crashing
import Foundation
import QuranAnnotations
import QuranKit

@MainActor
final class QuranAnnotationsObserver {
    // MARK: Lifecycle

    init(
        noteService: MobileSyncNoteService,
        highlightService: MobileSyncAyahHighlightService,
        collectionService: AyahBookmarkCollectionService,
        readingBookmarkService: MobileSyncReadingBookmarkService,
        quran: Quran,
        overlayService: VerseOverlayService
    ) {
        self.noteService = noteService
        self.highlightService = highlightService
        self.collectionService = collectionService
        self.readingBookmarkService = readingBookmarkService
        self.quran = quran
        self.overlayService = overlayService
    }

    deinit {
        notesTask?.cancel()
        highlightsTask?.cancel()
        collectionsTask?.cancel()
        readingBookmarksTask?.cancel()
    }

    // MARK: Internal

    @Published private(set) var notes: [Note] = []
    private(set) var collections: [AyahBookmarkCollection] = []
    /// The placed reading bookmarks, set after `readingBookmarkSlots`.
    @Published private(set) var readingBookmarks: [PlacedReadingBookmark] = []
    /// Every slot, placed or not, with its name.
    private(set) var readingBookmarkSlots: [ReadingBookmark] = []

    /// `readingBookmarkSlots` once the first value has arrived, or nil while it's still loading.
    var loadedReadingBookmarkSlots: [ReadingBookmark]? {
        hasLoadedReadingBookmarks ? readingBookmarkSlots : nil
    }

    func start() {
        observe(
            noteService.notesSequence(quran: quran),
            task: \.notesTask,
            failureReason: "Failed to observe notes in Quran"
        ) { observer, notes in
            observer.updateNotes(notes)
        }
        observe(
            highlightService.highlightsSequence(quran: quran),
            task: \.highlightsTask,
            failureReason: "Failed to observe saved highlights in Quran"
        ) { observer, highlights in
            observer.updateHighlights(highlights)
        }
        observe(
            collectionService.collectionsSequence(quran: quran),
            task: \.collectionsTask,
            failureReason: "Failed to observe bookmark collections in Quran"
        ) { observer, collections in
            observer.updateCollections(collections)
        }
        observe(
            readingBookmarkService.readingBookmarksSequence(quran: quran),
            task: \.readingBookmarksTask,
            failureReason: "Failed to observe reading bookmarks in Quran"
        ) { observer, bookmarks in
            observer.updateReadingBookmarks(bookmarks)
        }
    }

    func stop() {
        notesTask?.cancel()
        notesTask = nil
        highlightsTask?.cancel()
        highlightsTask = nil
        collectionsTask?.cancel()
        collectionsTask = nil
        readingBookmarksTask?.cancel()
        readingBookmarksTask = nil
    }

    func notes(interacting verses: [AyahNumber]) -> [Note] {
        notes.filter { $0.intersects(verses: verses) }
    }

    func latestReadingBookmark(at placements: [PlacedReadingBookmark.Placement]) -> PlacedReadingBookmark? {
        readingBookmarks
            .filter { placements.contains($0.placement) }
            .max { $0.modifiedOn < $1.modifiedOn }
    }

    // MARK: Private

    private let quran: Quran
    private let overlayService: VerseOverlayService
    private let noteService: MobileSyncNoteService
    private let highlightService: MobileSyncAyahHighlightService
    private let collectionService: AyahBookmarkCollectionService
    private let readingBookmarkService: MobileSyncReadingBookmarkService
    private var notesTask: Task<Void, Never>?
    private var highlightsTask: Task<Void, Never>?
    private var collectionsTask: Task<Void, Never>?
    private var readingBookmarksTask: Task<Void, Never>?
    private var hasLoadedReadingBookmarks = false

    private func updateNotes(_ notes: [Note]) {
        self.notes = notes
        overlayService.overlays.notedVerses = Set(notes.flatMap(\.verses))
    }

    private func observe<Sequence: AsyncSequence>(
        _ sequence: Sequence,
        task: ReferenceWritableKeyPath<QuranAnnotationsObserver, Task<Void, Never>?>,
        failureReason: String,
        receive: @escaping @MainActor (QuranAnnotationsObserver, Sequence.Element) -> Void
    ) {
        guard self[keyPath: task] == nil else { return }

        self[keyPath: task] = Task { [weak self] in
            defer {
                // A cancelled task must not clear a replacement started after stop().
                if !Task.isCancelled {
                    self?[keyPath: task] = nil
                }
            }

            do {
                for try await value in sequence {
                    guard !Task.isCancelled, let self else { return }
                    receive(self, value)
                }
            } catch is CancellationError {
            } catch {
                if !Task.isCancelled {
                    crasher.recordError(error, reason: failureReason)
                }
            }
        }
    }

    private func updateHighlights(_ verses: [AyahNumber: HighlightColor]) {
        overlayService.overlays.colorHighlights = verses
    }

    private func updateCollections(_ collections: [AyahBookmarkCollection]) {
        self.collections = collections
        overlayService.overlays.collectionVerses = Set(collections.flatMap { $0.bookmarks.map(\.ayah) })
    }

    private func updateReadingBookmarks(_ slots: [ReadingBookmark]) {
        let bookmarks = slots.compactMap(PlacedReadingBookmark.init)
        hasLoadedReadingBookmarks = true
        readingBookmarkSlots = slots
        readingBookmarks = bookmarks
        overlayService.overlays.readingBookmarks = bookmarks
    }
}
