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

    /// For a screen without an ayah to highlight or save. With nothing to do next on that screen, it offers
    /// the help page about which kind of bookmark to use.
    /// - Parameter learnMore: Opens that help page. It runs once the alert has closed.
    public static func make(learnMore: @escaping @MainActor () -> Void) -> UIAlertController {
        let alert = UIAlertController(
            title: l("bookmarks.reading.limit.title"),
            message: l("bookmarks.reading.limit.message-outside-reader"),
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: l("button.learn-more"), style: .default) { _ in learnMore() })
        let ok = UIAlertAction(title: l("button.ok"), style: .default)
        alert.addAction(ok)
        // OK stays the answer Return gives; Learn More is the way out for someone the limit surprised.
        alert.preferredAction = ok
        return alert
    }
}
