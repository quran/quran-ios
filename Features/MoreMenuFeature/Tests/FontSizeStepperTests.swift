import QuranText
import SwiftUI
import XCTest
@testable import MoreMenuFeature

final class FontSizeStepperTests: XCTestCase {
    func test_withoutSystemSize_stepsToTheNeighborUpToTheEnds() {
        XCTAssertEqual(FontSizeStepper.nextSize(from: .large, direction: -1, systemSize: nil), .medium)
        XCTAssertEqual(FontSizeStepper.nextSize(from: .large, direction: 1, systemSize: nil), .xLarge)
        XCTAssertNil(FontSizeStepper.nextSize(from: .xSmall, direction: -1, systemSize: nil))
        XCTAssertNil(FontSizeStepper.nextSize(from: .accessibility5, direction: 1, systemSize: nil))
    }

    func test_atTheDefaultSystemSize_stepsLikeWithoutIt() {
        for fontSize in FontSize.allCases {
            for direction in [-1, 1] {
                XCTAssertEqual(
                    FontSizeStepper.nextSize(from: fontSize, direction: direction, systemSize: .large),
                    FontSizeStepper.nextSize(from: fontSize, direction: direction, systemSize: nil),
                    "\(fontSize) \(direction)"
                )
            }
        }
    }

    /// At the largest system size, every in-app size from Large up shows the largest text.
    func test_atTheLargestSystemSize_disablesIncreaseAndSkipsClampedSizesWhenDecreasing() {
        XCTAssertNil(FontSizeStepper.nextSize(from: .large, direction: 1, systemSize: .accessibility5))
        XCTAssertNil(FontSizeStepper.nextSize(from: .accessibility5, direction: 1, systemSize: .accessibility5))
        XCTAssertEqual(FontSizeStepper.nextSize(from: .accessibility5, direction: -1, systemSize: .accessibility5), .medium)
        XCTAssertEqual(FontSizeStepper.nextSize(from: .medium, direction: 1, systemSize: .accessibility5), .large)
    }

    /// At the smallest system size, every in-app size from Large down shows the smallest text.
    func test_atTheSmallestSystemSize_disablesDecreaseAndSkipsClampedSizesWhenIncreasing() {
        XCTAssertNil(FontSizeStepper.nextSize(from: .large, direction: -1, systemSize: .xSmall))
        XCTAssertNil(FontSizeStepper.nextSize(from: .xSmall, direction: -1, systemSize: .xSmall))
        XCTAssertEqual(FontSizeStepper.nextSize(from: .xSmall, direction: 1, systemSize: .xSmall), .xLarge)
    }
}
