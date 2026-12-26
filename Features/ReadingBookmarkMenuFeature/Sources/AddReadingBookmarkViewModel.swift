//
//  AddReadingBookmarkViewModel.swift
//

import AnnotationsService
import FeaturesSupport
import Foundation
import NoorUI
import QuranAnnotations

@MainActor
final class AddReadingBookmarkViewModel: ObservableObject {
    // MARK: Lifecycle

    /// - Parameter bookmarks: What the caller shows, with a color free in `slotsToAdd`.
    /// - Parameter place: Where the new bookmark goes, or nil to leave it not set.
    /// - Parameter added: Takes the new bookmark, with its saved toast when it has a place.
    /// - Parameter limitReached: Called when no color is left.
    init(
        service: MobileSyncReadingBookmarkService,
        actions: ReadingBookmarkActions,
        bookmarks: ReadingBookmarks,
        place: ReadingBookmarkPlace?,
        added: @escaping @MainActor (ReadingBookmark, Toast?) -> Void,
        limitReached: @escaping @MainActor () -> Void
    ) {
        self.service = service
        self.actions = actions
        self.bookmarks = bookmarks
        latestBookmarks = bookmarks
        self.place = place
        self.added = added
        self.limitReached = limitReached
        slot = bookmarks.slotsToAdd.first ?? .teal
    }

    // MARK: Internal

    let place: ReadingBookmarkPlace?
    @Published var name = ""
    @Published var error: Error?
    @Published private(set) var slot: ReadingBookmarkSlot

    /// The color a tap on the ribbon switches to, or nil when no other is left.
    var nextSlot: ReadingBookmarkSlot? {
        let slots = bookmarks.all.map(\.slot)
        guard let index = slots.firstIndex(of: slot) else {
            return nil
        }
        return (slots[(index + 1)...] + slots[..<index]).first { freeSlots.contains($0) }
    }

    var suggestedNames: [String] {
        SuggestedReadingBookmarkNames.unused(in: bookmarks)
    }

    var canAdd: Bool {
        !isAdding && !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    func isSelected(_ suggestedName: String) -> Bool {
        SuggestedReadingBookmarkNames.isSame(suggestedName, name)
    }

    func start() async {
        do {
            for try await bookmarks in service.readingBookmarksSequence(quran: bookmarks.quran) {
                latestBookmarks = bookmarks
                showLatestBookmarks()
            }
        } catch is CancellationError {
        } catch {
            self.error = error
        }
    }

    func switchColor() {
        if !isAdding, let nextSlot {
            slot = nextSlot
        }
    }

    func add() async {
        guard canAdd else {
            return
        }
        guard freeSlots.contains(slot) else {
            limitReached()
            return
        }

        isAdding = true
        do {
            let (bookmark, toast) = try await actions.add(named: name, in: slot, at: place, quran: bookmarks.quran)
            // Stays adding while the sheet closes, so a second tap can't add another.
            added(bookmark, toast)
        } catch is ReadingBookmarkInUseError {
            // Another device took the color, or it holds a place this mushaf can't show.
            refusedSlots.insert(slot)
            finishAdding()
            if freeSlots.isEmpty {
                limitReached()
            }
        } catch is CancellationError {
            finishAdding()
        } catch {
            finishAdding()
            self.error = error
        }
    }

    // MARK: Private

    private let service: MobileSyncReadingBookmarkService
    private let actions: ReadingBookmarkActions
    private let added: @MainActor (ReadingBookmark, Toast?) -> Void
    private let limitReached: @MainActor () -> Void

    @Published private var bookmarks: ReadingBookmarks
    /// Not shown while adding, or the new bookmark would switch the color as the sheet closes.
    private var latestBookmarks: ReadingBookmarks
    @Published private var isAdding = false
    private var refusedSlots: Set<ReadingBookmarkSlot> = []

    private var freeSlots: [ReadingBookmarkSlot] {
        bookmarks.slotsToAdd.filter { !refusedSlots.contains($0) }
    }

    private func finishAdding() {
        isAdding = false
        showLatestBookmarks()
    }

    private func showLatestBookmarks() {
        guard !isAdding else {
            return
        }
        bookmarks = latestBookmarks
        if !freeSlots.contains(slot), let nextSlot {
            slot = nextSlot
        }
    }
}
