//
//  UIBarButtonItem+ReaderBookmark.swift
//
//
//  Created by Mohamed Afifi on 2026-11-24.
//

import Localization
import NoorUI
import QuranAnnotations
import UIKit

/// The reader's bookmark button, in its own bar and in the rail.
extension UIBarButtonItem {
    /// The reading bookmark button, disabled until `configureReadingBookmark` gives it the likely reading.
    static func readingBookmark() -> UIBarButtonItem {
        let view = ReaderReadingBookmarkButtonView()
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
        view.tap = tap
        view.longPress = showAll
        view.accessibilityValue = button.accessibilityValue
        view.accessibilityHint = button.accessibilityHint
        view.accessibilityCustomActions = button.isEnabled
            ? [UIAccessibilityCustomAction(name: l("bookmarks.reading.title")) { _ in
                showAll()
                return true
            }]
            : nil
        if #available(iOS 16.0, *) {
            menuRepresentation = UIAction(
                title: button.menuTitle,
                image: image?.withTintColor(button.slot.color, renderingMode: .alwaysOriginal),
                attributes: button.isEnabled ? [] : .disabled
            ) { _ in tap() }
        }
    }
}
