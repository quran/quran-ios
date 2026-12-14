import UIKit
import XCTest
@testable import QuranViewFeature

@MainActor
final class ShareSheetCompletionTests: XCTestCase {
    func test_completedActivity_isReportedOnce() {
        let (sheet, reports) = makeSheet()

        sheet.completionWithItemsHandler?(.copyToPasteboard, true, nil, nil)
        sheet.completionWithItemsHandler?(nil, false, nil, nil)

        XCTAssertEqual(reports.values, [Report(activityType: .copyToPasteboard, completed: true)])
    }

    func test_closingTheSheet_isReportedAsNotCompleted() {
        let (sheet, reports) = makeSheet()

        sheet.completionWithItemsHandler?(nil, false, nil, nil)

        XCTAssertEqual(reports.values, [Report(activityType: nil, completed: false)])
    }

    func test_cancellingAnActivitysOwnUI_waitsForTheSheetToClose() {
        let (sheet, reports) = makeSheet()

        sheet.completionWithItemsHandler?(.mail, false, nil, nil)
        XCTAssertEqual(reports.values, [])

        sheet.completionWithItemsHandler?(nil, false, nil, nil)
        XCTAssertEqual(reports.values, [Report(activityType: nil, completed: false)])
    }

    func test_cancellingAnActivitysOwnUI_thenCompletingAnother_reportsTheCompletedOne() {
        let (sheet, reports) = makeSheet()

        sheet.completionWithItemsHandler?(.mail, false, nil, nil)
        sheet.completionWithItemsHandler?(.message, true, nil, nil)

        XCTAssertEqual(reports.values, [Report(activityType: .message, completed: true)])
    }

    // MARK: Private

    private struct Report: Equatable {
        let activityType: UIActivity.ActivityType?
        let completed: Bool
    }

    private final class Reports {
        var values: [Report] = []
    }

    private func makeSheet() -> (UIActivityViewController, Reports) {
        let reports = Reports()
        let sheet = UIActivityViewController(activityItems: ["Text"], applicationActivities: nil)
        sheet.setCompletionWhenDone { activityType, completed in
            reports.values.append(Report(activityType: activityType, completed: completed))
        }
        return (sheet, reports)
    }
}
