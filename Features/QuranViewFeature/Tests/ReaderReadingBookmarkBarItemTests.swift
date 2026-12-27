import AnnotationsService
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

    func test_overflowMenu_actsLikeATapAndSaysWhatItDoes() throws {
        guard #available(iOS 16.0, *) else {
            throw XCTSkip("Bar items have overflow menu representations from iOS 16")
        }
        var tapCount = 0
        item.configureReadingBookmark(button, tap: { tapCount += 1 }, showAll: {})

        let action = try XCTUnwrap(item.menuRepresentation as? UIAction)
        action.performWithSender(nil, target: nil)

        XCTAssertEqual(action.title, lFormat("bookmarks.reading.set-named-here", l("highlight.color.teal")))
        XCTAssertEqual(tapCount, 1)
    }

    func test_voiceOver_saysItsAReadingBookmarkAndWhichOneAndWhere() throws {
        item.configureReadingBookmark(button, tap: {}, showAll: {})

        let view = try XCTUnwrap(item.customView)
        XCTAssertEqual(view.accessibilityLabel, l("ayah.menu.reading-bookmark.title"))
        XCTAssertEqual(view.accessibilityValue, l("highlight.color.teal") + l("list.separator.comma") + l("bookmarks.reading.not-placed"))
    }

    func test_voiceOverHint_saysWhatATapDoes() {
        let here = page(20)
        XCTAssertEqual(hint(teal: nil), l("bookmarks.reading.set-here.hint"))
        XCTAssertEqual(hint(teal: page(10)), l("bookmarks.reading.move-here.hint"))
        XCTAssertEqual(hint(teal: here), l("bookmarks.reading.clear.hint"))
        XCTAssertEqual(hint(teal: here, others: [bookmark(.red, at: page(10))]), l("bookmarks.reading.choices.hint"))
    }

    // MARK: Private

    private lazy var item = UIBarButtonItem.readingBookmark()

    /// The only bookmark, unplaced, so a tap sets it here.
    private var button: ReaderReadingBookmarkButton {
        button(teal: nil)
    }

    private func hint(teal place: Page?, others: [ReadingBookmark] = []) -> String? {
        item.configureReadingBookmark(button(teal: place, others: others), tap: {}, showAll: {})
        return item.customView?.accessibilityHint
    }

    private func button(teal place: Page?, others: [ReadingBookmark] = []) -> ReaderReadingBookmarkButton {
        let bookmarks = ReadingBookmarks([bookmark(.teal, at: place)] + others, quran: .hafsMadani1405)
        return ReaderReadingBookmarkButton(bookmarks[.teal], in: bookmarks, lastUsed: nil, target: .pages(page(20), [page(20)]))
    }

    private func bookmark(_ slot: ReadingBookmarkSlot, at page: Page?) -> ReadingBookmark {
        ReadingBookmark(id: "", slot: slot, place: page.map(ReadingBookmarkPlace.page), modifiedOn: .distantPast)
    }

    private func page(_ number: Int) -> Page {
        Page(quran: .hafsMadani1405, pageNumber: number)!
    }
}
