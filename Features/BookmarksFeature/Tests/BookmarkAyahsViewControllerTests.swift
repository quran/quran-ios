import AnalyticsFake
import AuthenticationClientFake
import FeaturesSupport
import MobileCoreTestSupport
import QuranKit
import SystemDependenciesFake
import UIKit
import XCTest
@testable import AnnotationsService
@testable import BookmarksFeature

@MainActor
final class BookmarkAyahsViewControllerTests: XCTestCase {
    private let database = MobileSyncTestDatabase.shared

    override func setUp() async throws {
        try await super.setUp()
        try await database.reset()
    }

    override func tearDown() async throws {
        try await database.reset()
        try await super.tearDown()
    }

    func test_searchFieldStaysVisibleAndStartsInactive() throws {
        let sut = BookmarkAyahsViewController(viewModel: makeViewModel())
        sut.loadViewIfNeeded()

        let searchController = try XCTUnwrap(sut.navigationItem.searchController)
        XCTAssertFalse(sut.navigationItem.hidesSearchBarWhenScrolling)
        XCTAssertFalse(searchController.isActive)
        XCTAssertFalse(searchController.hidesNavigationBarDuringPresentation)
    }

    func test_typing_updatesTheSearchTerm() throws {
        let viewModel = makeViewModel()
        let sut = BookmarkAyahsViewController(viewModel: viewModel)
        sut.loadViewIfNeeded()
        let searchBar = try XCTUnwrap(sut.navigationItem.searchController?.searchBar)

        searchBar.text = "dua"
        searchBar.delegate?.searchBar?(searchBar, textDidChange: "dua")

        XCTAssertEqual(viewModel.searchTerm, "dua")
        XCTAssertEqual(searchBar.text, "dua")
    }

    func test_clearingTheTermInTheViewModel_clearsTheSearchField() throws {
        let viewModel = makeViewModel()
        let sut = BookmarkAyahsViewController(viewModel: viewModel)
        sut.loadViewIfNeeded()
        let searchBar = try XCTUnwrap(sut.navigationItem.searchController?.searchBar)
        searchBar.text = "dua"
        searchBar.delegate?.searchBar?(searchBar, textDidChange: "dua")

        viewModel.searchTerm = ""

        XCTAssertEqual(searchBar.text, "")
    }

    // While searching, `dismiss` on the sheet's own screen would close only the search it presents.
    func test_done_dismissesFromTheSheetsPresenter() throws {
        let sut = BookmarkAyahsViewController(viewModel: makeViewModel())
        sut.loadViewIfNeeded()
        let presenter = PresenterSpy()
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        window.rootViewController = presenter
        window.makeKeyAndVisible()
        defer { window.isHidden = true }
        presenter.present(UINavigationController(rootViewController: sut), animated: false)

        let done = try XCTUnwrap(sut.navigationItem.rightBarButtonItems?.first?.primaryAction)
        done.performWithSender(nil, target: nil)

        XCTAssertEqual(presenter.dismissCount, 1)
    }

    private func makeViewModel() -> BookmarkAyahsViewModel {
        BookmarkAyahsViewModel(
            verses: [AyahNumber(quran: .hafsMadani1405, sura: 1, ayah: 7)!],
            collections: [],
            ayahBookmarkCollectionService: AyahBookmarkCollectionService(quranDataService: database.quranDataService),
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
