import UIKit
import XCTest
@testable import UIx

/// Checks only the position: presenting needs a window scene, which the package test runner doesn't have.
@MainActor
final class PopoverPresenterTests: XCTestCase {
    func test_opensBelow_withRoomOnBothSides() {
        XCTAssertEqual(popover(besideRowsFrom: 320, to: 400, height: 300), 408 ... 708)
    }

    func test_opensAbove_whenItDoesNotFitBelowInTheWindow() {
        XCTAssertEqual(popover(besideRowsFrom: 100, to: 200, height: 300, viewY: 400), 192 ... 492)
    }

    func test_coversTheSideWithMoreRoom_whenItFitsOnNeitherSide() {
        let available = window.bounds.inset(by: window.safeAreaInsets).insetBy(dx: 0, dy: 8)
        XCTAssertEqual(popover(besideRowsFrom: 150, to: 600, height: 300), available.maxY - 300 ... available.maxY)
        XCTAssertEqual(popover(besideRowsFrom: 250, to: 750, height: 300), available.minY ... available.minY + 300)
    }

    // MARK: Private

    private let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 400, height: 800))

    /// Where the popover's top and bottom land in an 800-point window.
    private func popover(
        besideRowsFrom minY: CGFloat,
        to maxY: CGFloat,
        height: CGFloat,
        viewY: CGFloat = 0
    ) -> ClosedRange<CGFloat> {
        let view = UIView(frame: CGRect(x: 0, y: viewY, width: 400, height: 800))
        window.addSubview(view)
        let rows = CGRect(x: 0, y: minY, width: 400, height: maxY - minY)
        let center = view.convert(view.popoverCenter(beside: rows, height: height), to: window).midY
        return center - height / 2 ... center + height / 2
    }
}
