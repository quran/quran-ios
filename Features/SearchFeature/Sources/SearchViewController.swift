//
//  SearchViewController.swift
//
//
//  Created by Mohamed Afifi on 2023-07-20.
//

import Combine
import Foundation
import Localization
import NoorUI
import SwiftUI
import VLogging

final class SearchViewController: UIViewController, UISearchBarDelegate {
    // MARK: Lifecycle

    init(viewModel: SearchViewModel) {
        self.viewModel = viewModel
        searchResultsViewController = UIHostingController(rootView: SearchView(viewModel: viewModel))
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    @MainActor
    dynamic required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: Internal

    override var supportedInterfaceOrientations: UIInterfaceOrientationMask {
        if UIDevice.current.userInterfaceIdiom == .phone {
            return .portrait
        } else {
            return super.supportedInterfaceOrientations
        }
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = l("tab.search")

        addFullScreenChild(searchResultsViewController)

        search.install(in: navigationItem, hidesSearchBarWhenScrolling: false)
        navigationItem.rightBarButtonItem = search.barButtonItem
        definesPresentationContext = true

        viewModel.$searchTerm
            .receive(on: DispatchQueue.main)
            .sink { [weak self] searchTerm in
                self?.search.searchBar.text = searchTerm
            }
            .store(in: &cancellables)

        viewModel.$uiState
            .receive(on: DispatchQueue.main)
            .sink { [weak self] uiState in
                if case .search = uiState {
                    self?.search.searchBar.endEditing(true)
                }
            }
            .store(in: &cancellables)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        // Deactivating the search controller when leaving clears the search bar text.
        search.searchBar.text = viewModel.searchTerm
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        if case .entry = viewModel.uiState {
            // Adds the search bar to the window, without which it can't be focused.
            navigationController?.view.layoutIfNeeded()
            search.searchBar.becomeFirstResponder()
        }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        search.deactivate()
    }

    // MARK: - Search delegate methods

    func searchBar(_ searchBar: UISearchBar, textDidChange searchText: String) {
        // Debug only: search text must not reach Crashlytics, which receives info and above.
        logger.debug("[Search] textDidChange to \(searchText)")
        viewModel.autocomplete(searchText)
    }

    func searchBarTextDidBeginEditing(_ searchBar: UISearchBar) {
        logger.info("[Search] searchBarTextDidBeginEditing")
    }

    func searchBarTextDidEndEditing(_ searchBar: UISearchBar) {
        logger.info("[Search] searchBarTextDidEndEditing")
    }

    func searchBarSearchButtonClicked(_ searchBar: UISearchBar) {
        logger.info("[Search] searchBarSearchButtonClicked")
        // Debug only: search text must not reach Crashlytics, which receives info and above.
        logger.debug("[Search] searchBarSearchButtonClicked \(searchBar.text ?? "")")
        viewModel.searchForUserTypedTerm()
    }

    func searchBarCancelButtonClicked(_ searchBar: UISearchBar) {
        logger.info("[Search] searchBarCancelButtonClicked")
        viewModel.reset()
    }

    // MARK: Private

    private var cancellables: Set<AnyCancellable> = []
    private let viewModel: SearchViewModel
    private lazy var search = NavigationSearch(
        placeholder: l("search.placeholder.text"),
        delegate: self,
        hidesNavigationBarDuringPresentation: true
    )
    private let searchResultsViewController: UIHostingController<SearchView>
}
