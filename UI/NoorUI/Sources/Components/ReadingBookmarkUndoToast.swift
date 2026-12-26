import Foundation
import Localization
import QuranAnnotations
import QuranLocalization

/// The toasts shown after setting, moving, clearing, or deleting a reading bookmark.
///
/// Each names the reading as the action that changed it did: `name`, or "Reading bookmark" when it's nil.
public enum ReadingBookmarkUndoToast {
    public static func saved(
        _ bookmark: PlacedReadingBookmark,
        name: String?,
        showsExplanation: Bool,
        undo: @escaping () -> Void
    ) -> Toast {
        makeToast(
            message(bookmark, name: name, key: "ayah.menu.reading-bookmark.saved", namedKey: "bookmarks.reading.named.saved"),
            subtitle: showsExplanation ? .text(l("ayah.menu.reading-bookmark.saved.explanation")) : nil,
            icon: icon(bookmark.slot, style: .filled),
            undo: undo
        )
    }

    public static func moved(
        to bookmark: PlacedReadingBookmark,
        from previousPlace: ReadingBookmarkPlace,
        name: String?,
        showsExplanation: Bool,
        undo: @escaping () -> Void
    ) -> Toast {
        makeToast(
            message(bookmark, name: name, key: "ayah.menu.reading-bookmark.moved-to", namedKey: "bookmarks.reading.named.moved-to"),
            subtitle: showsExplanation
                ? .text(l("ayah.menu.reading-bookmark.moved.explanation"))
                : .localizedFormat("bookmarks.reading.toast.moved-from", shortLocationTitle(previousPlace)),
            icon: icon(bookmark.slot, style: .filled),
            undo: undo
        )
    }

    public static func cleared(
        _ bookmark: PlacedReadingBookmark,
        name: String?,
        undo: @escaping () -> Void
    ) -> Toast {
        makeToast(
            .text(name.map { lFormat("bookmarks.reading.named.cleared", $0) } ?? l("ayah.menu.reading-bookmark.cleared")),
            subtitle: previousLocation(bookmark.place),
            icon: icon(bookmark.slot, style: .outline),
            undo: undo
        )
    }

    /// Names the bookmark by its color when it had no name.
    public static func deleted(_ bookmark: ReadingBookmark, undo: @escaping () -> Void) -> Toast {
        makeToast(
            .text(lFormat("bookmarks.reading.named.deleted", bookmark.displayName)),
            subtitle: bookmark.place.map(previousLocation),
            icon: icon(bookmark.slot, style: .outline),
            undo: undo
        )
    }

    private static func makeToast(
        _ message: MultipartText,
        subtitle: MultipartText? = nil,
        icon: Toast.Icon,
        undo: @escaping () -> Void
    ) -> Toast {
        var toast = Toast(
            message,
            subtitle: subtitle,
            icon: icon,
            action: ToastAction(title: l("button.undo"), handler: undo)
        )
        toast.replacementGroup = .readingBookmark
        return toast
    }

    private static func message(_ bookmark: PlacedReadingBookmark, name: String?, key: String, namedKey: String) -> MultipartText {
        let location = locationTitle(bookmark.place)
        guard let name else {
            return MultipartText.localizedFormat(key, location)
        }
        return MultipartText.localizedFormat(namedKey, .text(name), location)
    }

    private static func icon(_ slot: ReadingBookmarkSlot, style: ReadingBookmarkIcon.Style) -> Toast.Icon {
        Toast.Icon(style.systemImage, color: slot.swiftUIColor)
    }

    private static func previousLocation(_ place: ReadingBookmarkPlace) -> MultipartText {
        .localizedFormat("bookmarks.reading.toast.was-at", locationTitle(place))
    }

    /// A page without its sura, which the toast's message usually names already.
    private static func shortLocationTitle(_ place: ReadingBookmarkPlace) -> MultipartText {
        switch place {
        case .ayah:
            locationTitle(place)
        case .page(let page):
            .text(page.localizedName)
        }
    }

    private static func locationTitle(_ place: ReadingBookmarkPlace) -> MultipartText {
        switch place {
        case .ayah(let ayah):
            return "\(ayah: ayah)"
        case .page(let page):
            return "\(page: page)"
        }
    }
}
