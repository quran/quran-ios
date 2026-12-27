//
//  BookmarkAyahsViewController.swift
//

import Localization
import NoorUI
import QuranKit
import SwiftUI
import UIKit
import UIx
import VLogging

@MainActor
final class BookmarkAyahsViewController: SheetHostingController<BookmarkAyahsView>, UISearchBarDelegate {
    // MARK: Lifecycle

    init(viewModel: BookmarkAyahsViewModel) {
        self.viewModel = viewModel
        super.init(rootView: BookmarkAyahsView(viewModel: viewModel))
        configureTitle(for: viewModel.verses)
        navigationItem.largeTitleDisplayMode = .never
        configureItems()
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

    override func viewDidLoad() {
        super.viewDidLoad()

        search.install(in: navigationItem, hidesSearchBarWhenScrolling: false)
        definesPresentationContext = true

        viewModel.endSearch = { [weak self] in
            self?.search.searchBar.text = ""
            self?.search.deactivate()
        }
    }

    func searchBar(_ searchBar: UISearchBar, textDidChange searchText: String) {
        // Debug only, so search text does not reach Crashlytics.
        logger.debug("[Bookmark Ayahs] search textDidChange to \(searchText)")
        viewModel.searchTerm = searchText
    }

    func searchBarCancelButtonClicked(_ searchBar: UISearchBar) {
        logger.info("[Bookmark Ayahs] search cancel")
        // UIKit closes the search next. Closing it here too would close the whole sheet before iOS 27.
        viewModel.searchTerm = ""
    }

    // MARK: Private

    private let viewModel: BookmarkAyahsViewModel
    private lazy var search = NavigationSearch(
        placeholder: l("bookmarks.collections.search.placeholder.text"),
        delegate: self,
        hidesNavigationBarDuringPresentation: false
    )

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

    private func configureItems() {
        navigationItem.leftBarButtonItem = NavigationBarButton.close { [weak self] in
            // While searching, `self.dismiss` would close only the search.
            self?.presentingViewController?.dismiss(animated: true)
        }
        navigationItem.rightBarButtonItems = [search.barButtonItem].compactMap { $0 }
    }
}
