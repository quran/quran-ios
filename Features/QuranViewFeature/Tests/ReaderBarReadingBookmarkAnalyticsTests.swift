import AnalyticsFake
import XCTest
@testable import QuranViewFeature

final class ReaderBarReadingBookmarkAnalyticsTests: XCTestCase {
    func test_readerBarReadingBookmark_logsWhatThePopoverDid() {
        let analytics = AnalyticsLibrarySpy()

        analytics.readerBarReadingBookmark(.setHere)
        analytics.readerBarReadingBookmark(.moveHere)
        analytics.readerBarReadingBookmark(.clear)

        XCTAssertEqual(analytics.events, [
            .init(name: "ReaderBarReadingBookmark", value: "SetHere"),
            .init(name: "ReaderBarReadingBookmark", value: "MoveHere"),
            .init(name: "ReaderBarReadingBookmark", value: "Clear"),
        ])
    }

    func test_readerPageReadingBookmark_isItsOwnEvent() {
        let analytics = AnalyticsLibrarySpy()

        analytics.readerPageReadingBookmark(.clear)

        XCTAssertEqual(analytics.events, [.init(name: "ReaderPageReadingBookmark", value: "Clear")])
    }

    func test_readerBarReadingBookmarksList_logsHowTheListOpened() {
        let analytics = AnalyticsLibrarySpy()

        analytics.readerBarReadingBookmarksList(from: .chevron)
        analytics.readerBarReadingBookmarksList(from: .longPress)

        XCTAssertEqual(analytics.events, [
            .init(name: "ReaderBarReadingBookmarksList", value: "Chevron"),
            .init(name: "ReaderBarReadingBookmarksList", value: "LongPress"),
        ])
    }
}
