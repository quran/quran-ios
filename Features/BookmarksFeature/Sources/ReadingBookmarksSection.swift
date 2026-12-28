//
//  ReadingBookmarksSection.swift
//

import AnnotationsService
import Localization
import NoorUI
import QuranAnnotations
import SwiftUI
import UIx

@MainActor
struct ReadingBookmarksSection: View {
    // MARK: Internal

    let bookmarks: [ReadingBookmark]
    let isEditing: Bool
    let select: @MainActor (ReadingBookmark) -> Void
    let rename: @MainActor (ReadingBookmark) -> Void
    let clear: AsyncItemAction<PlacedReadingBookmark>
    let delete: AsyncItemAction<ReadingBookmark>
    let add: @MainActor () -> Void

    var body: some View {
        NoorBasicSection(
            title: l("bookmarks.reading.title"),
            description: BookmarkSectionDescription.text(
                l("bookmarks.reading.section-description"),
                itemCount: bookmarks.count(where: \.isInUse)
            )
        ) {
            NoorListRows(
                bookmarks.map(Row.init),
                canDelete: { $0.bookmark.isInUse },
                onDelete: { row in
                    { await delete(row.bookmark) }
                }
            ) { row in
                ReadingBookmarkListItem(bookmark: row.bookmark, action: .sync { select(row.bookmark) })
                    .noorItemContextMenu(
                        isEnabled: !isEditing,
                        open: openAction(for: row.bookmark),
                        rename: renameAction(for: row.bookmark),
                        clear: clearAction(for: row.bookmark)
                    )
            }

            if !isEditing {
                NoorListItem(
                    image: .init(.plusCircle, color: .accentColor),
                    title: .text(l("bookmarks.reading.new")),
                    titleColor: .accentColor,
                    action: .sync { add() }
                )
                .deleteDisabled(true)
            }
        }
    }

    // MARK: Private

    private struct Row: Identifiable {
        struct ID: Hashable {
            let slot: ReadingBookmarkSlot
            let isInUse: Bool
        }

        let bookmark: ReadingBookmark

        /// So deleting the last one, when it's teal, replaces its row with the empty teal's.
        var id: ID {
            ID(slot: bookmark.slot, isInUse: bookmark.isInUse)
        }
    }

    private func openAction(for bookmark: ReadingBookmark) -> (@MainActor () -> Void)? {
        guard bookmark.place != nil else {
            return nil
        }
        return { select(bookmark) }
    }

    private func renameAction(for bookmark: ReadingBookmark) -> (@MainActor () -> Void)? {
        guard bookmark.isInUse else {
            return nil
        }
        return { rename(bookmark) }
    }

    private func clearAction(for bookmark: ReadingBookmark) -> (@MainActor () -> Void)? {
        guard let placed = PlacedReadingBookmark(bookmark) else {
            return nil
        }
        return { Task { await clear(placed) } }
    }
}
