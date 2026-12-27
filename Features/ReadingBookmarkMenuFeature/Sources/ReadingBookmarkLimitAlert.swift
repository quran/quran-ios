//
//  ReadingBookmarkLimitAlert.swift
//

import Localization
import UIKit

@MainActor
public enum ReadingBookmarkLimitAlert {
    /// The actions run once the alert has closed.
    public static func make(
        highlight: @escaping @MainActor () -> Void,
        saveToCollection: @escaping @MainActor () -> Void
    ) -> UIAlertController {
        let alert = UIAlertController(
            title: l("bookmarks.reading.limit.title"),
            message: l("bookmarks.reading.limit.message"),
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: l("bookmarks.reading.limit.highlight"), style: .default) { _ in highlight() })
        alert.addAction(UIAlertAction(title: l("ayah.menu.save-to-collection"), style: .default) { _ in saveToCollection() })
        alert.addAction(UIAlertAction(title: l("button.cancel"), style: .cancel))
        return alert
    }

    /// For a screen without an ayah to highlight or save.
    public static func make() -> UIAlertController {
        let alert = UIAlertController(
            title: l("bookmarks.reading.limit.title"),
            message: l("bookmarks.reading.limit.message-outside-reader"),
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: l("button.ok"), style: .default))
        return alert
    }
}
