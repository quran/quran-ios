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
        label.attributedText = Self.cappingFontSize(of: title.attributedString(ofSize: .body))
        label.accessibilityLabel = title.accessibilityText
        navigationItem.titleView = label
    }

    /// Stops the title growing past the largest non-accessibility size, like the system's navigation titles, so
    /// accessibility sizes don't truncate it to the sura name. Scales every run alike to keep the sura font's proportions.
    private static func cappingFontSize(of title: NSAttributedString) -> NSAttributedString {
        let maxSize = UIFont.preferredFont(
            forTextStyle: .body,
            compatibleWith: UITraitCollection(preferredContentSizeCategory: .extraExtraExtraLarge)
        ).pointSize
        let scale = maxSize / UIFont.preferredFont(forTextStyle: .body).pointSize
        guard scale < 1 else {
            return title
        }
        let result = NSMutableAttributedString(attributedString: title)
        result.enumerateAttribute(.font, in: NSRange(location: 0, length: result.length)) { value, range, _ in
            if let font = value as? UIFont {
                result.addAttribute(.font, value: font.withSize(font.pointSize * scale), range: range)
            }
        }
        return result
    }

    private func configureDoneButton() {
        navigationItem.rightBarButtonItem = NavigationBarButton.done { [weak self] in
            self?.dismiss(animated: true)
        }
    }
}
#endif
