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
    /// VoiceOver gets the menu's choices as custom actions too.
    func configureReadingBookmark(
        _ button: ReaderReadingBookmarkButton,
        select: @escaping @MainActor (ReaderReadingBookmarkButton.MenuItem) -> Void
    ) {
        image = (button.isHere ? NoorSystemImage.bookmark : .bookmarkOutline).uiImage
        tintColor = button.slot.color
        accessibilityLabel = button.title
        menu = UIMenu(children: button.menu.map { section in
            UIMenu(options: .displayInline, children: section.map { item in
                UIAction(
                    title: item.title,
                    image: item.image,
                    attributes: item.isDestructive ? .destructive : []
                ) { _ in select(item) }
            })
        })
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
