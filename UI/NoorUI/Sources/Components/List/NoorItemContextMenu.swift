import Localization
import SwiftUI
import UIx

public extension View {
    /// The long-press menu for an item the user can manage: Open, Rename, Clear, Delete and Delete All, each when the
    /// item has it. An item with nothing but Open doesn't get a menu.
    ///
    /// Delete goes through the enclosing `NoorListRows` row's own delete, which also backs its swipe and Edit mode.
    func noorItemContextMenu(
        isEnabled: Bool = true,
        open: (@MainActor () -> Void)?,
        rename: (@MainActor () -> Void)? = nil,
        clear: (@MainActor () -> Void)? = nil,
        deleteAll: (@MainActor () -> Void)? = nil
    ) -> some View {
        modifier(NoorItemContextMenu(isEnabled: isEnabled, open: open, rename: rename, clear: clear, deleteAll: deleteAll))
    }
}

private struct NoorItemContextMenu: ViewModifier {
    let isEnabled: Bool
    let open: (@MainActor () -> Void)?
    let rename: (@MainActor () -> Void)?
    let clear: (@MainActor () -> Void)?
    let deleteAll: (@MainActor () -> Void)?

    @Environment(\.noorListRowDelete) private var delete

    func body(content: Content) -> some View {
        content
            .contextMenu {
                if isEnabled, rename != nil || clear != nil || delete != nil || deleteAll != nil {
                    NoorItemMenuItems(open: open, rename: rename, clear: clear, delete: delete, deleteAll: deleteAll)
                }
            }
    }
}

/// The item menu's buttons, shared by the long-press menu and menus that items present themselves.
struct NoorItemMenuItems: View {
    let open: (@MainActor () -> Void)?
    var rename: (@MainActor () -> Void)?
    var clear: (@MainActor () -> Void)?
    var delete: (@MainActor () -> Void)?
    let deleteAll: (@MainActor () -> Void)?

    var body: some View {
        if let open {
            Button(action: open) {
                Label { Text(l("bookmarks.reading.open")) } icon: { NoorSystemImage.book.image }
            }
        }
        if let rename {
            Button(action: rename) {
                Label { Text(l("bookmarks.collections.rename")) } icon: { NoorSystemImage.edit.image }
            }
        }
        if let clear {
            Button(action: clear) {
                Label { Text(l("bookmarks.reading.clear")) } icon: { NoorSystemImage.clearBookmark.image }
            }
        }
        if let delete {
            Button(role: .destructive, action: delete) {
                Label { Text(l("button.delete")) } icon: { NoorSystemImage.delete.image }
            }
        }
        if let deleteAll {
            Button(role: .destructive, action: deleteAll) {
                Label { Text(l("bookmarks.delete-all")) } icon: { NoorSystemImage.delete.image }
            }
        }
    }
}
