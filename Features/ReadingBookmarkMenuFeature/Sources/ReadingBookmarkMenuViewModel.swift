import AnnotationsService
import Combine
import FeaturesSupport
import NoorUI
import QuranAnnotations
import QuranKit
import SwiftUI

@MainActor
final class ReadingBookmarkMenuViewModel: ObservableObject {
    struct Item: Identifiable, ReadingBookmarkDisplayable {
        let slot: ReadingBookmarkSlot
        let name: String?
        let place: ReadingBookmarkPlace?

        var id: ReadingBookmarkSlot { slot }
    }

    typealias Target = ReadingBookmarkTarget

    // MARK: Lifecycle

    /// - Parameter bookmarks: The bookmarks the caller already has, shown until `start` reads them, or nil.
    init(
        service: MobileSyncReadingBookmarkService,
        actions: ReadingBookmarkActions,
        target: Target,
        bookmarks: ReadingBookmarks? = nil
    ) {
        self.service = service
        self.actions = actions
        self.target = target
        storedBookmarks = bookmarks
    }

    // MARK: Internal

    let target: Target
    @Published var error: Error?
    @Published var draftNames: [ReadingBookmarkSlot: String] = [:]
    @Published private(set) var editMode: EditMode = .inactive

    var items: [Item] {
        guard let storedBookmarks else {
            return []
        }
        return ReadingBookmarkSlot.allCases.map { slot in
            let bookmark = storedBookmarks[slot]
            return Item(slot: slot, name: bookmark.name, place: bookmark.place)
        }
    }

    /// The reading the reader bar's button acts on, or nil while the bookmarks load.
    var likelyBookmark: ReadingBookmark? {
        storedBookmarks.map { actions.suggested(in: $0, at: target) }
    }

    var isFirstRun: Bool {
        // Not while editing, so a slot cleared elsewhere can't hide the Done button mid-edit.
        // A named slot means the user has set these up before, so they keep the Edit button.
        let items = items
        return !editMode.isEditing && !items.isEmpty && items.allSatisfy { $0.place == nil && $0.name == nil }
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
        isMutating = true
        defer {
            isMutating = false
        }

        do {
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
            return true
        } catch is CancellationError {
            return false
        } catch {
            self.error = error
            return false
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

    /// Removes `slot`'s bookmark when it's here, and otherwise sets it or moves it here.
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
            let change = try await actions.toggle(bookmark, at: target, naming: .distinct)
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
    /// Nil while they load.
    @Published private var storedBookmarks: ReadingBookmarks?
    @Published private(set) var isMutating = false
}
