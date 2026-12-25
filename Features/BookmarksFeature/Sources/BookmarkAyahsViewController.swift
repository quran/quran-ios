//
//  BookmarkAyahsViewController.swift
//

import Combine
import Localization
import NoorUI
import QuranKit
import SwiftUI
import UIKit
import VLogging

@MainActor
final class BookmarkAyahsViewController: UIHostingController<BookmarkAyahsView>, UISearchBarDelegate {
    // MARK: Lifecycle

    init(viewModel: BookmarkAyahsViewModel) {
        self.viewModel = viewModel
        super.init(rootView: BookmarkAyahsView(viewModel: viewModel))
        configureTitle(for: viewModel.verses)
        navigationItem.largeTitleDisplayMode = .never
        configureTrailingItems()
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

        // Received synchronously, so a term never arrives after newer text was typed and ends that search.
        viewModel.$searchTerm
            .sink { [weak self] term in
                guard let search = self?.search, search.searchBar.text != term else { return }
                search.searchBar.text = term
                if term.isEmpty {
                    search.deactivate()
                }
            }
            .store(in: &cancellables)
    }

    func searchBar(_ searchBar: UISearchBar, textDidChange searchText: String) {
        // Debug only: search text must not reach Crashlytics, which receives info and above.
        logger.debug("[Bookmark Ayahs] search textDidChange to \(searchText)")
        viewModel.searchTerm = searchText
    }

    func searchBarCancelButtonClicked(_ searchBar: UISearchBar) {
        logger.info("[Bookmark Ayahs] search cancel")
        viewModel.searchTerm = ""
    }

    // MARK: Private

    private let viewModel: BookmarkAyahsViewModel
    private lazy var search = NavigationSearch(
        placeholder: l("bookmarks.collections.search.placeholder.text"),
        delegate: self,
        hidesNavigationBarDuringPresentation: false
    )
    private var cancellables: Set<AnyCancellable> = []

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

    private func configureTrailingItems() {
        let done = NavigationBarButton.done { [weak self] in
            // Dismissing from the sheet's presenter also closes an active search, which this controller presents:
            // `self.dismiss` would close only the search.
            self?.presentingViewController?.dismiss(animated: true)
        }
        navigationItem.rightBarButtonItems = [done, search.barButtonItem].compactMap { $0 }
    }
}
