import Analytics
import AnnotationsService
import Combine
import FeaturesSupport
import NoorUI
import QuranAnnotations
import QuranKit
import SwiftUI

@MainActor
final class ReadingBookmarkMenuViewModel: ObservableObject {
    struct Item: Identifiable, Equatable, ReadingBookmarkDisplayable {
        let slot: ReadingBookmarkSlot
        let name: String?
        let place: ReadingBookmarkPlace?

        var id: ReadingBookmarkSlot { slot }

        var canDelete: Bool {
            name != nil || place != nil
        }
    }

    typealias Add = @MainActor (ReadingBookmarks, ReadingBookmarkTarget) -> Void
    typealias Target = ReadingBookmarkTarget

    // MARK: Lifecycle

    /// - Parameter bookmarks: The bookmarks the caller already has, shown until `start` reads them, or nil.
    /// - Parameter add: Opens the sheet that adds a bookmark, or says there's no room for one.
    /// - Parameter undoFailed: Can come after this dialog closes, since the toast can outlive it. Also gets a failure
    ///   to save the names left in Edit when it closes.
    init(
        service: MobileSyncReadingBookmarkService,
        actions: ReadingBookmarkActions,
        target: Target,
        analytics: AnalyticsLibrary,
        bookmarks: ReadingBookmarks? = nil,
        add: @escaping Add,
        undoFailed: @escaping @MainActor (Error) -> Void
    ) {
        self.service = service
        self.actions = actions
        self.target = target
        self.analytics = analytics
        addAction = add
        self.undoFailed = undoFailed
        storedBookmarks = bookmarks
        actions.suggestionChanges
            .sink { [weak self] in self?.objectWillChange.send() }
            .store(in: &cancellables)
    }

    // MARK: Internal

    let target: Target
    @Published var error: Error?
    @Published var draftNames: [ReadingBookmarkSlot: String] = [:]
    @Published private(set) var editMode: EditMode = .inactive

    /// Also lists the likely one, even just cleared, and those being named, which a sync could take from under the keyboard.
    var items: [Item] {
        guard let storedBookmarks, let likelyBookmark else {
            return []
        }
        let listed = Set(storedBookmarks.enabled.map(\.slot) + [likelyBookmark.slot] + draftNames.keys)
        return storedBookmarks.all.filter { listed.contains($0.slot) }.map { bookmark in
            Item(slot: bookmark.slot, name: bookmark.name, place: bookmark.place)
        }
    }

    /// Not in Edit, where opening the sheet would lose the names typed so far.
    var showsAdd: Bool {
        storedBookmarks != nil && !editMode.isEditing
    }

    /// The reading the reader bar's button acts on, or nil while the bookmarks load.
    var likelyBookmark: ReadingBookmark? {
        storedBookmarks.map { actions.suggested(in: $0, at: target) }
    }

    var editModeBinding: Binding<EditMode> {
        Binding(
            get: { self.editMode },
            set: { mode in
                if mode.isEditing {
                    self.beginEditing()
                } else {
                    Task { @MainActor in
                        await self.finishEditing()
                    }
                }
            }
        )
    }

    func add() {
        guard let storedBookmarks, !isMutating else {
            return
        }
        addAction(storedBookmarks, target)
    }

    func beginEditing() {
        draftNames = [:]
        editMode = .active
    }

    func finishEditing() async {
        if await saveNames(in: ReadingBookmarkSlot.allCases) {
            editMode = .inactive
        }
    }

    func saveNames(in slots: [ReadingBookmarkSlot]) async -> Bool {
        guard storedBookmarks != nil, !isMutating else { return false }

        do {
            try await writeNames(in: slots)
            return true
        } catch is CancellationError {
            return false
        } catch {
            self.error = error
            return false
        }
    }

    /// Keeps the names typed in Edit when the list closes without Done, like when tapping outside it.
    /// An emptied field keeps its stored name, since closing offers no Undo. Done clears it.
    func saveNamesOnClose() async {
        guard storedBookmarks != nil, !draftNames.isEmpty else {
            return
        }
        // Another change may still be saving, like the name the Return key submitted.
        for await isMutating in $isMutating.values where !isMutating {
            break
        }
        draftNames = draftNames.filter { !$0.value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

        do {
            try await writeNames(in: ReadingBookmarkSlot.allCases)
        } catch is CancellationError {
        } catch {
            // The list is gone, so its own alert can't show this.
            undoFailed(error)
        }
    }

    func start() async {
        do {
            for try await bookmarks in service.readingBookmarksSequence(quran: target.quran) {
                storedBookmarks = bookmarks
            }
        } catch is CancellationError {
        } catch {
            storedBookmarks = storedBookmarks ?? ReadingBookmarks([], quran: target.quran)
            self.error = error
        }
    }

    /// Also drops a name typed for `slot` and not saved yet.
    func delete(_ slot: ReadingBookmarkSlot) async -> Toast? {
        guard let bookmark = storedBookmarks?[slot], !isMutating else {
            return nil
        }

        isMutating = true
        defer {
            isMutating = false
        }

        do {
            let (deleted, toast) = try await actions.delete(bookmark, quran: target.quran, undoFailed: undoFailed)
            analytics.readingBookmarkDeleted(from: .reader)
            draftNames.removeValue(forKey: slot)
            storedBookmarks = storedBookmarks?.replacing(deleted)
            return toast
        } catch is CancellationError {
            return nil
        } catch {
            self.error = error
            return nil
        }
    }

    /// Clears `slot`'s bookmark when it's here, and otherwise sets it or moves it here.
    func select(_ slot: ReadingBookmarkSlot) async -> Toast? {
        guard let bookmark = storedBookmarks?[slot], !isMutating else {
            return nil
        }

        isMutating = true
        defer {
            isMutating = false
        }

        do {
            // Each row names its reading, so the toast does too.
            let change = try await actions.toggle(bookmark, at: target, naming: .distinct, undoFailed: undoFailed)
            storedBookmarks = storedBookmarks?.replacing(change.bookmark)
            return change.toast
        } catch is CancellationError {
            return nil
        } catch {
            self.error = error
            return nil
        }
    }

    // MARK: Private

    private let service: MobileSyncReadingBookmarkService
    private let actions: ReadingBookmarkActions
    private let analytics: AnalyticsLibrary
    private let addAction: Add
    private let undoFailed: @MainActor (Error) -> Void
    private var cancellables: Set<AnyCancellable> = []
    /// Nil while they load.
    @Published private var storedBookmarks: ReadingBookmarks?
    @Published private(set) var isMutating = false

    private func writeNames(in slots: [ReadingBookmarkSlot]) async throws {
        isMutating = true
        defer {
            isMutating = false
        }

        for slot in slots {
            guard let draft = draftNames[slot] else { continue }
            let name = draft.trimmingCharacters(in: .whitespacesAndNewlines)
            if name != (storedBookmarks?[slot].name ?? "") {
                let renamed = try await service.renameReadingBookmark(
                    in: slot,
                    name: name.isEmpty ? nil : name,
                    quran: target.quran
                )
                storedBookmarks = storedBookmarks?.replacing(renamed)
            }
            draftNames.removeValue(forKey: slot)
        }
    }
}
