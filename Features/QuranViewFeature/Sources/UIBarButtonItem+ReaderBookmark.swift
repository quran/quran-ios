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
    /// Shows the likely reading's ribbon, filled when it's on the pages on screen, with the long-press menu.
    /// VoiceOver gets the menu's choices as custom actions, and the bar's overflow menu offers the tap and them.
    func configureReadingBookmark(
        _ button: ReaderReadingBookmarkButton,
        tap: @escaping @MainActor () -> Void,
        select: @escaping @MainActor (ReaderReadingBookmarkButton.MenuItem) -> Void
    ) {
        let image = (button.isHere ? NoorSystemImage.bookmark : .bookmarkOutline).uiImage
        self.image = image
        // The outline is a thin line on the bar, so it takes the higher-contrast color in light mode.
        tintColor = button.isHere ? button.slot.color : button.slot.outlineColor
        isEnabled = button.isEnabled
        accessibilityLabel = button.title
        accessibilityValue = button.accessibilityValue
        let sections = button.menu.map { section in
            UIMenu(options: .displayInline, children: section.map { item in
                UIAction(
                    title: item.title,
                    image: item.image,
                    attributes: item.isDestructive ? .destructive : []
                ) { _ in select(item) }
            })
        }
        menu = sections.isEmpty ? nil : UIMenu(children: sections)
        if #available(iOS 16.0, *) {
            let tapAction = UIAction(
                title: button.title,
                image: image?.withTintColor(button.slot.color, renderingMode: .alwaysOriginal),
                attributes: button.isEnabled ? [] : .disabled
            ) { _ in tap() }
            menuRepresentation = UIMenu(title: button.title, image: image, children: [tapAction] + sections)
        }
        accessibilityCustomActions = button.menu.flatMap { $0 }.map { item in
            UIAccessibilityCustomAction(name: item.title) { _ in
                select(item)
                return true
            }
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

#if QURAN_SYNC
extension ReaderReadingBookmarkButton.MenuItem {
    var title: String {
        switch self {
        case .toggle(_, let title, _):
            title
        case .showAll:
            l("bookmarks.reading.all")
        }
    }

    var isDestructive: Bool {
        switch self {
        case .toggle(_, _, let isDestructive):
            isDestructive
        case .showAll:
            false
        }
    }

    /// The reading's ribbon in its color, or the reading bookmarks icon for the list.
    var image: UIImage? {
        switch self {
        case .toggle(let slot, _, let isDestructive):
            (isDestructive ? NoorSystemImage.bookmarkOutline : .bookmark).uiImage?
                .withTintColor(slot.color, renderingMode: .alwaysOriginal)
        case .showAll:
            ReadingBookmarkIcon.image(style: .outline, badge: .ellipsis)
        }
    }
}
#endif
