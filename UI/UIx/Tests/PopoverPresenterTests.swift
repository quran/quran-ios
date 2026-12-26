import UIKit
import XCTest
@testable import UIx

/// Which sides a popover may open on. UIKit picks among them once it's presented, which needs a window scene that the
/// package test runner doesn't have.
@MainActor
final class PopoverPresenterTests: XCTestCase {
    func test_opensOnlyBelow_withRoomOnBothSides() {
        XCTAssertEqual(directions(sourceMaxY: 400, height: 300), .up)
    }

    func test_leavesTheSideToUIKit_whenTheArrowDoesNotFitBelow() {
        XCTAssertEqual(directions(sourceMaxY: 500, height: 300), [.up, .down])
    }

    func test_measuresTheRoomInTheWindow_notInTheSourceView() {
        XCTAssertEqual(directions(sourceMaxY: 200, height: 300, viewY: 300), [.up, .down])
    }

    // MARK: Private

    private func directions(sourceMaxY: CGFloat, height: CGFloat, viewY: CGFloat = 0) -> UIPopoverArrowDirection {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 400, height: 800))
        let view = UIView(frame: CGRect(x: 0, y: viewY, width: 400, height: 800))
        window.addSubview(view)
        return view.popoverArrowDirections(below: CGRect(x: 0, y: sourceMaxY - 50, width: 400, height: 50), height: height)
    }
}
