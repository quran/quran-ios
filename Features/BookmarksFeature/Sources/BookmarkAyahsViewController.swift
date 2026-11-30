#if QURAN_SYNC
//
//  BookmarkAyahsViewController.swift
//

import NoorUI
import QuranKit
import SwiftUI
import UIKit

@MainActor
final class BookmarkAyahsViewController: UIHostingController<BookmarkAyahsView> {
    // MARK: Lifecycle

    init(viewModel: BookmarkAyahsViewModel) {
        super.init(rootView: BookmarkAyahsView(viewModel: viewModel))
        configureTitle(for: viewModel.verses)
        navigationItem.largeTitleDisplayMode = .never
        configureDoneButton()
    }

    @available(*, unavailable)
    dynamic required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: Internal

    static func title(for verses: [AyahNumber]) -> MultipartText? {
        guard let start = verses.first, let end = verses.last else {
            return nil
        }
        return "\(ayahRange: start ... end)"
    }

    // MARK: Private

    private func configureTitle(for verses: [AyahNumber]) {
        guard let title = Self.title(for: verses) else {
            return
        }

        let label = UILabel()
        // Stops growing past the largest non-accessibility size, like the system's navigation titles, so
        // accessibility sizes don't truncate it to the sura name.
        label.attributedText = title.attributedString(ofSize: .body, maximumContentSizeCategory: .extraExtraExtraLarge)
        label.accessibilityLabel = title.accessibilityText
        navigationItem.titleView = label
    }

    private func configureDoneButton() {
        navigationItem.rightBarButtonItem = NavigationBarButton.done { [weak self] in
            self?.dismiss(animated: true)
        }
    }
}
#endif
