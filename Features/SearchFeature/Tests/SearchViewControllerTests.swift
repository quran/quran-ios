//
//  SearchViewControllerTests.swift
//
//
//  Created by Mohamed Afifi on 2026-12-25.
//

import AnalyticsFake
import QuranResources
import QuranTextKit
import ReadingService
import UIKit
import XCTest
@testable import SearchFeature

/// Leaves the screen with a push, not a tab switch, which never finishes in a test process without an app.
@MainActor
final class SearchViewControllerTests: XCTestCase {
    // MARK: Internal

    override func setUp() async throws {
        try await super.setUp()
        SearchRecentsService.shared.reset()
        databasesURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: databasesURL, withIntermediateDirectories: true)
        viewModel = SearchViewModel(
            analytics: AnalyticsLibrarySpy(),
            searchService: CompositeSearcher(
                databasesURL: databasesURL,
                quranFileURL: QuranResources.quranUthmaniV2Database
            ),
            navigateTo: { _ in }
        )
        sut = SearchViewController(viewModel: viewModel)
        window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
    }

    override func tearDown() async throws {
        window.isHidden = true
        window = nil
        sut = nil
        viewModel = nil
        SearchRecentsService.shared.reset()
        try? FileManager.default.removeItem(at: databasesURL)
        databasesURL = nil
        try await super.tearDown()
    }

    func test_appearing_focusesTheSearchFieldEachTime() async {
        await show()
        await waitUntil { self.isEditing }

        await leave()
        XCTAssertFalse(isEditing)
        await comeBack()

        await waitUntil { self.isEditing }
    }

    func test_submitting_closesTheKeyboard() async throws {
        await show()
        await waitUntil { self.isEditing }

        let searchBar = try searchController.searchBar
        sut.searchBar(searchBar, textDidChange: "الرحمن")
        sut.searchBarSearchButtonClicked(searchBar)

        await waitUntil { !self.isEditing }
    }

    func test_reappearingWithSearchResults_leavesTheKeyboardClosed() async {
        await show()
        await search()

        await leave()
        await comeBack()

        XCTAssertFalse(isEditing)
    }

    func test_reappearingAfterTheReadingChanged_focusesTheSearchField() async {
        let originalReading = ReadingPreferences.shared.reading
        defer { ReadingPreferences.shared.reading = originalReading }
        await show()
        await search()

        await leave()
        ReadingPreferences.shared.reading = originalReading == .hafs_1421 ? .hafs_1405 : .hafs_1421
        await comeBack()

        await waitUntil { self.isEditing }
    }

    func test_cancelling_leavesTheKeyboardClosed() async throws {
        await show()
        await waitUntil { self.isEditing }

        // What tapping Cancel does: UIKit tells the delegate, then closes the search.
        let searchController = try searchController
        sut.searchBarCancelButtonClicked(searchController.searchBar)
        searchController.isActive = false
        await drainMainQueue()

        XCTAssertFalse(isEditing)
    }

    // MARK: Private

    private var databasesURL: URL!
    private var viewModel: SearchViewModel!
    private var sut: SearchViewController!
    private var window: UIWindow!
    private let navigationSpy = NavigationSpy()

    private var searchController: UISearchController {
        get throws { try XCTUnwrap(sut.navigationItem.searchController) }
    }

    private var isEditing: Bool {
        sut.navigationItem.searchController?.searchBar.searchTextField.isFirstResponder ?? false
    }

    private func show() async {
        let navigationController = UINavigationController(rootViewController: sut)
        navigationController.delegate = navigationSpy
        // UIKit places the search field differently outside a tab bar.
        let tabBarController = UITabBarController()
        tabBarController.viewControllers = [navigationController]
        window.rootViewController = tabBarController
        window.makeKeyAndVisible()
        await waitUntil { self.navigationSpy.shown === self.sut }
    }

    private func search() async {
        await waitUntil { self.isEditing }
        viewModel.search(for: "الرحمن")
        await waitUntil {
            if case .searchResult = self.viewModel.searchState {
                return true
            }
            return false
        }
    }

    private func leave() async {
        let nextScreen = UIViewController()
        sut.navigationController?.pushViewController(nextScreen, animated: false)
        await waitUntil { self.navigationSpy.shown === nextScreen }
    }

    private func comeBack() async {
        sut.navigationController?.popViewController(animated: false)
        await waitUntil { self.navigationSpy.shown === self.sut }
        await drainMainQueue()
    }

    /// Lets the screen react to state changes, which it receives on the main queue.
    private func drainMainQueue() async {
        await withCheckedContinuation { continuation in
            DispatchQueue.main.async { continuation.resume() }
        }
    }
}

/// UIKit calls `didShow` after the screen's `viewDidAppear`.
private final class NavigationSpy: NSObject, UINavigationControllerDelegate {
    private(set) weak var shown: UIViewController?

    func navigationController(_ navigationController: UINavigationController, didShow viewController: UIViewController, animated: Bool) {
        shown = viewController
    }
}
