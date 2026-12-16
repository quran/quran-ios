#if QURAN_SYNC
import FeaturesSupport
import Localization
import QuranKit
import UIKit
import XCTest
@testable import QuranViewFeature

@MainActor
final class ReaderReadingBookmarkBarItemTests: XCTestCase {
    // MARK: Internal

    func test_voiceOverAction_opensTheReadingBookmarksList() throws {
        var showAllCount = 0
        item.configureReadingBookmark(button, tap: {}, showAll: { showAllCount += 1 })

        let actions = try XCTUnwrap(item.customView?.accessibilityCustomActions)
        XCTAssertEqual(actions.map(\.name), [l("bookmarks.reading.title")])
        _ = try XCTUnwrap(actions.first?.actionHandler)(actions[0])

        XCTAssertEqual(showAllCount, 1)
    }

    func test_overflowMenu_offersTheTapAndTheList() throws {
        guard #available(iOS 16.0, *) else {
            throw XCTSkip("Bar items have overflow menu representations from iOS 16")
        }
        item.configureReadingBookmark(button, tap: {}, showAll: {})

        let menu = try XCTUnwrap(item.menuRepresentation as? UIMenu)

        XCTAssertEqual(menu.children.map(\.title), [l("bookmarks.reading.likely.set-here"), l("bookmarks.reading.title")])
    }

    // MARK: Private

    private lazy var item = UIBarButtonItem.readingBookmark {}

    /// The likely reading, unplaced, so a tap sets it here.
    private var button: ReaderReadingBookmarkButton {
        let page = Page(quran: .hafsMadani1405, pageNumber: 20)!
        return ReaderReadingBookmarkButton(likelySlot: .teal, bookmarks: [], target: .pages(page, [page]))
    }
}
#endif
