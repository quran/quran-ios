import AnalyticsFake
import AppDependenciesFake
import AuthenticationClientFake
import FeaturesSupport
import QuranKit
import SystemDependenciesFake
import UIKit
import XCTest
@testable import BookmarksFeature

@MainActor
final class BookmarkAyahsViewControllerTests: BookmarkCollectionsTestCase {
    func test_cancellingSearch_clearsTheTermAndLeavesClosingTheSearchToUIKit() throws {
        let viewModel = makeViewModel()
        let searchController = try showSearching(for: "dua", viewModel: viewModel)
        let searchBar = searchController.searchBar

        searchBar.delegate?.searchBarCancelButtonClicked?(searchBar)

        XCTAssertEqual(viewModel.searchTerm, "")
        XCTAssertTrue(searchController.isActive)
    }

    func test_creatingCollection_clearsAndClosesTheSearch() async throws {
        let viewModel = makeViewModel()
        let searchController = try showSearching(for: "dua", viewModel: viewModel)
        viewModel.newCollectionName = "Study"

        _ = await viewModel.createPendingCollection()

        XCTAssertEqual(viewModel.searchTerm, "")
        XCTAssertEqual(searchController.searchBar.text, "")
        XCTAssertFalse(searchController.isActive)
    }

    func test_close_dismissesFromTheSheetsPresenter() throws {
        let sut = BookmarkAyahsViewController(viewModel: makeViewModel())
        let presenter = PresenterSpy()
        showInWindow(presenter)
        presenter.present(UINavigationController(rootViewController: sut), animated: false)

        let close = try XCTUnwrap(sut.navigationItem.leftBarButtonItem?.primaryAction)
        close.performWithSender(nil, target: nil)

        XCTAssertEqual(presenter.dismissCount, 1)
    }

    func test_sheet_optsOutOfTheVerticalBar() throws {
        guard #available(iOS 27.1, *) else {
            throw XCTSkip("The vertical bar behavior needs iOS 27.1.")
        }
        let sheet = BookmarkAyahsBuilder(container: AppDependenciesFake()).build(verses: [], collections: [])

        XCTAssertEqual(sheet.preferredVerticalBarBehavior, .disabled)
        XCTAssertNil(sheet.childForPreferredVerticalBarBehavior)
    }

    private func showSearching(for term: String, viewModel: BookmarkAyahsViewModel) throws -> UISearchController {
        let sut = BookmarkAyahsViewController(viewModel: viewModel)
        showInWindow(UINavigationController(rootViewController: sut))

        let searchController = try XCTUnwrap(sut.navigationItem.searchController)
        searchController.isActive = true
        XCTAssertTrue(searchController.isActive)
        let searchBar = searchController.searchBar
        searchBar.text = term
        searchBar.delegate?.searchBar?(searchBar, textDidChange: term)
        XCTAssertEqual(viewModel.searchTerm, term)
        return searchController
    }

    private func showInWindow(_ viewController: UIViewController) {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        window.rootViewController = viewController
        window.makeKeyAndVisible()
        window.layoutIfNeeded()
        addTeardownBlock { @MainActor in
            window.isHidden = true
        }
    }

    private func makeViewModel() -> BookmarkAyahsViewModel {
        BookmarkAyahsViewModel(
            verses: [AyahNumber(quran: .hafsMadani1405, sura: 1, ayah: 7)!],
            collections: [],
            ayahBookmarkCollectionService: makeService(),
            signInNudge: SyncSignInNudge(
                authenticationClient: UnavailableAuthenticationClient(),
                analytics: AnalyticsLibrarySpy(),
                time: SystemTimeFake(),
                signInViewControllers: { [] }
            )
        )
    }
}

private final class PresenterSpy: UIViewController {
    private(set) var dismissCount = 0

    override func dismiss(animated flag: Bool, completion: (() -> Void)? = nil) {
        dismissCount += 1
    }
}
