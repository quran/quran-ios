#if QURAN_SYNC
import FeaturesSupport
import Localization
import QuranAnnotations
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

    func test_overflowMenu_opensThePopoverLikeATap() throws {
        guard #available(iOS 16.0, *) else {
            throw XCTSkip("Bar items have overflow menu representations from iOS 16")
        }
        var tapCount = 0
        item.configureReadingBookmark(button, tap: { tapCount += 1 }, showAll: {})

        let action = try XCTUnwrap(item.menuRepresentation as? UIAction)
        action.performWithSender(nil, target: nil)

        XCTAssertEqual(action.title, l("ayah.menu.reading-bookmark.title"))
        XCTAssertEqual(tapCount, 1)
    }

    func test_voiceOver_saysItsAReadingBookmarkAndWhichOneAndWhere() throws {
        let page = page(20)
        let named = ReadingBookmark(id: "1", slot: .orange, placement: .page(page), modifiedOn: Date(), name: "Khatmah")
        let here = ReaderReadingBookmarkButton(likelySlot: .orange, bookmarks: [named], target: .pages(page, [page]))

        item.configureReadingBookmark(here, tap: {}, showAll: {})

        let view = try XCTUnwrap(item.customView)
        XCTAssertEqual(view.accessibilityLabel, l("ayah.menu.reading-bookmark.title"))
        XCTAssertEqual(view.accessibilityValue, "Khatmah" + l("list.separator.comma") + l("bookmarks.reading.saved-here"))
    }

    func test_voiceOver_unplacedReading_saysItsColorAndThatItsNotPlaced() throws {
        item.configureReadingBookmark(button, tap: {}, showAll: {})

        let view = try XCTUnwrap(item.customView)
        XCTAssertEqual(view.accessibilityValue, l("highlight.color.teal") + l("list.separator.comma") + l("bookmarks.reading.not-placed"))
    }

    // MARK: Private

    private lazy var item = UIBarButtonItem.readingBookmark {}

    /// The likely reading, unplaced, so its popover sets it here.
    private var button: ReaderReadingBookmarkButton {
        let page = page(20)
        return ReaderReadingBookmarkButton(likelySlot: .teal, bookmarks: [], target: .pages(page, [page]))
    }

    private func page(_ number: Int) -> Page {
        Page(quran: .hafsMadani1405, pageNumber: number)!
    }
}
#endif
