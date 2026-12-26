//
//  ReadingBookmarkLimitAlert.swift
//

import Localization
import UIKit

/// The alert that all three reading bookmarks are in use, which offers what has no limit instead.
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
}
