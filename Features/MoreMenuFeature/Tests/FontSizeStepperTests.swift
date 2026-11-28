import QuranText
import SwiftUI
import XCTest
@testable import MoreMenuFeature

final class FontSizeStepperTests: XCTestCase {
    func test_atTheDefaultSystemSize_stepsToTheNeighborUpToTheEnds() {
        let sizes = Array(FontSize.allCases.sorted().reversed())
        for (index, fontSize) in sizes.enumerated() {
            let smaller = index > 0 ? sizes[index - 1] : nil
            let larger = index < sizes.count - 1 ? sizes[index + 1] : nil
            XCTAssertEqual(FontSizeStepper.nextSize(from: fontSize, direction: -1, systemSize: .large), smaller, "\(fontSize)")
            XCTAssertEqual(FontSizeStepper.nextSize(from: fontSize, direction: 1, systemSize: .large), larger, "\(fontSize)")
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
