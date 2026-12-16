//
//  UIBarButtonItem+ReaderBookmark.swift
//
//
//  Created by Mohamed Afifi on 2026-11-24.
//

import Localization
import NoorUI
#if QURAN_SYNC
import QuranAnnotations
#endif
import UIKit

/// The reader's bookmark button, in its own bar and in the rail.
extension UIBarButtonItem {
    #if QURAN_SYNC
    /// The reading bookmark button, disabled until `configureReadingBookmark` gives it the likely reading. A tap opens
    /// its popover.
    static func readingBookmark(tap: @escaping @MainActor () -> Void) -> UIBarButtonItem {
        let view = ReaderReadingBookmarkButtonView(tap: tap)
        view.setRibbon(NoorSystemImage.bookmarkOutline.uiImage, color: .label)
        view.isEnabled = false
        view.accessibilityLabel = l("ayah.menu.reading-bookmark.title")
        let item = UIBarButtonItem(customView: view)
        item.isEnabled = false
        return item
    }

    /// Shows the likely reading's ribbon, filled when it's on the pages on screen. A long press opens the list of
    /// every reading bookmark, which VoiceOver gets as a custom action.
    func configureReadingBookmark(
        _ button: ReaderReadingBookmarkButton,
        tap: @escaping @MainActor () -> Void,
        showAll: @escaping @MainActor () -> Void
    ) {
        guard let view = customView as? ReaderReadingBookmarkButtonView else {
            return
        }
        let image = (button.isHere ? NoorSystemImage.bookmark : .bookmarkOutline).uiImage
        // The outline is a thin line on the bar, so it takes the higher-contrast color in light mode.
        view.setRibbon(image, color: button.isHere ? button.slot.color : button.slot.outlineColor)
        view.isEnabled = button.isEnabled
        isEnabled = button.isEnabled
        view.longPress = showAll
        view.accessibilityValue = button.accessibilityValue
        view.accessibilityCustomActions = button.isEnabled
            ? [UIAccessibilityCustomAction(name: l("bookmarks.reading.title")) { _ in
                showAll()
                return true
            }]
            : nil
        if #available(iOS 16.0, *) {
            // In the bar's overflow menu, the item opens its popover like a tap.
            menuRepresentation = UIAction(
                title: l("ayah.menu.reading-bookmark.title"),
                image: image?.withTintColor(button.slot.color, renderingMode: .alwaysOriginal),
                attributes: button.isEnabled ? [] : .disabled
            ) { _ in tap() }
        }
    }
    #else
    func configurePageBookmark(isBookmarked: Bool, defaultTintColor: UIColor?) {
        image = (isBookmarked ? NoorSystemImage.bookmark : .bookmarkOutline).uiImage
        accessibilityLabel = l(isBookmarked ? "bookmarks.page.remove" : "bookmarks.page.add")
        tintColor = isBookmarked ? .systemRed : defaultTintColor
    }
    #endif
}
