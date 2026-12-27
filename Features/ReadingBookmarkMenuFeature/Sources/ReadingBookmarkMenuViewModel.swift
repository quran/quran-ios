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
        let placement: ReadingBookmark.Placement

        var id: ReadingBookmarkSlot { slot }
    }

    typealias Target = ReadingBookmarkTarget

    // MARK: Lifecycle

    /// - Parameter bookmarks: The bookmarks the caller already has, shown until `start` reads them, or nil.
    init(
        service: MobileSyncReadingBookmarkService,
        actions: ReadingBookmarkActions,
        target: Target,
        bookmarks: [ReadingBookmark]? = nil
    ) {
        self.service = service
        self.actions = actions
        self.target = target
        storedBookmarks = bookmarks ?? []
        isLoading = bookmarks == nil
    }

    // MARK: Internal

    let target: Target
    @Published var error: Error?
    @Published var draftNames: [ReadingBookmarkSlot: String] = [:]
    @Published private(set) var editMode: EditMode = .inactive

    var items: [Item] {
        if isLoading {
            return []
        }
        return ReadingBookmarkSlot.allCases.map { slot in
            let bookmark = bookmark(in: slot)
            return Item(
                slot: slot,
                name: bookmark?.name,
                placement: bookmark?.placement ?? .unplaced
            )
        }
    }

    /// The reading the reader bar's button acts on, or nil while the bookmarks load.
    var likelyBookmark: ReadingBookmark? {
        if isLoading {
            return nil
        }
        return storedBookmarks.readingBookmark(in: actions.likelySlot(among: storedBookmarks, at: target))
    }

    var isFirstRun: Bool {
        // Not while editing, so a slot cleared elsewhere can't hide the Done button mid-edit.
        // A named slot means the user has set these up before, so they keep the Edit button.
        let items = items
        return !editMode.isEditing && !items.isEmpty && items.allSatisfy { $0.placement == .unplaced && $0.name == nil }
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
        guard !isLoading, !isMutating else { return false }
        isMutating = true
        defer {
            isMutating = false
        }

        do {
            for slot in slots {
                guard let draft = draftNames[slot] else { continue }
                let name = draft.trimmingCharacters(in: .whitespacesAndNewlines)
                if name != (bookmark(in: slot)?.name ?? "") {
                    let renamed = try await service.renameReadingBookmark(
                        in: slot,
                        name: name.isEmpty ? nil : name,
                        quran: target.quran
                    )
                    storedBookmarks.removeAll { $0.slot == slot }
                    storedBookmarks.append(renamed)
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
                isLoading = false
            }
        } catch is CancellationError {
        } catch {
            isLoading = false
            self.error = error
        }
    }

    /// Removes `slot`'s bookmark when it's here, and otherwise sets it or moves it here.
    func select(_ slot: ReadingBookmarkSlot) async -> Toast? {
        guard !isMutating else {
            return nil
        }

        isMutating = true
        defer {
            isMutating = false
        }

        do {
            // Each row names its reading, so the toast does too.
            let change = try await actions.toggle(slot, at: target, bookmarks: storedBookmarks, naming: .distinct)
            storedBookmarks.removeAll { $0.slot == slot }
            storedBookmarks.append(change.bookmark)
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
    @Published private var storedBookmarks: [ReadingBookmark]
    @Published private var isLoading: Bool
    @Published private(set) var isMutating = false

    private func bookmark(in slot: ReadingBookmarkSlot) -> ReadingBookmark? {
        storedBookmarks.first { $0.slot == slot }
    }
}
