import AnalyticsFake
import UIKit
import XCTest
@testable import QuranViewFeature

final class AyahShareActivityAnalyticsTests: XCTestCase {
    func test_ayahShareActivity_logsTheCompletedActivityType() {
        let analytics = AnalyticsLibrarySpy()

        analytics.ayahShareActivity(.copyToPasteboard, completed: true)

        XCTAssertEqual(analytics.events, [.init(name: "AyahMenuShareActivity", value: UIActivity.ActivityType.copyToPasteboard.rawValue)])
    }

    func test_ayahShareActivity_logsCancelledWhenTheShareSheetIsDismissed() {
        let analytics = AnalyticsLibrarySpy()

        analytics.ayahShareActivity(nil, completed: false)

        XCTAssertEqual(analytics.events, [.init(name: "AyahMenuShareActivity", value: "cancelled")])
    }
}
