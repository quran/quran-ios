#if QURAN_SYNC
import Foundation
import Localization
import QuranAnnotations

/// The toasts shown after saving, moving, or removing a reading bookmark.
public enum ReadingBookmarkUndoToast {
    public static func saved(_ bookmark: PlacedReadingBookmark, showsExplanation: Bool) -> Toast {
        Toast(
            message(bookmark, key: "ayah.menu.reading-bookmark.saved", namedKey: "bookmarks.reading.named.saved"),
            subtitle: showsExplanation ? .text(l("ayah.menu.reading-bookmark.saved.explanation")) : nil,
            icon: icon(bookmark, style: .filled),
            duration: showsExplanation ? explanationDuration : Toast.defaultDuration
        )
    }

    public static func moved(
        to bookmark: PlacedReadingBookmark,
        showsExplanation: Bool,
        undo: @escaping () -> Void
    ) -> Toast {
        makeToast(
            message(bookmark, key: "ayah.menu.reading-bookmark.moved-to", namedKey: "bookmarks.reading.named.moved-to"),
            subtitle: showsExplanation ? .text(l("ayah.menu.reading-bookmark.moved.explanation")) : nil,
            icon: icon(bookmark, style: .filled),
            duration: showsExplanation ? explanationDuration : Toast.defaultDuration,
            undo: undo
        )
    }

    public static func removed(
        _ bookmark: PlacedReadingBookmark,
        undo: @escaping () -> Void
    ) -> Toast {
        makeToast(
            message(bookmark, key: "ayah.menu.reading-bookmark.removed", namedKey: "bookmarks.reading.named.removed"),
            icon: icon(bookmark, style: .outline),
            undo: undo
        )
    }

    private static let explanationDuration: TimeInterval = 6

    private static func makeToast(
        _ message: MultipartText,
        subtitle: MultipartText? = nil,
        icon: Toast.Icon,
        duration: TimeInterval = Toast.defaultDuration,
        undo: @escaping () -> Void
    ) -> Toast {
        Toast(
            message,
            subtitle: subtitle,
            icon: icon,
            action: ToastAction(title: l("button.undo"), handler: undo),
            duration: duration
        )
    }

    /// Names a named bookmark, like "Khatmah moved to page 3", and calls any other a reading bookmark.
    private static func message(_ bookmark: PlacedReadingBookmark, key: String, namedKey: String) -> MultipartText {
        let location = locationTitle(bookmark.placement)
        guard let name = bookmark.name else {
            return MultipartText.localizedFormat(key, location)
        }
        return MultipartText.localizedFormat(namedKey, .text(name), location)
    }

    private static func icon(_ bookmark: PlacedReadingBookmark, style: ReadingBookmarkIcon.Style) -> Toast.Icon {
        Toast.Icon(style.systemImage, color: bookmark.slot.swiftUIColor)
    }

    private static func locationTitle(_ placement: PlacedReadingBookmark.Placement) -> MultipartText {
        switch placement {
        case .ayah(let ayah):
            return "\(ayah: ayah)"
        case .page(let page):
            return "\(page: page)"
        }
    }
}
#endif
