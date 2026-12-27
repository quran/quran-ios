import Localization
import QuranText
import SwiftUI
import UIKit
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

    // MARK: VoiceOver

    @MainActor
    func test_buttons_nameTheTextTheyChangeAndReadTheCurrentSize() {
        let buttons = accessibilityElements(of: FontSizeStepper(label: "Quran Size", fontSize: .constant(.medium)))

        let labels = ["menu.fontSize.smaller", "menu.fontSize.larger"].map { "Quran Size" + l("list.separator.comma") + l($0) }
        let value = lFormat("menu.fontSize.position", 3, 12)
        XCTAssertEqual(buttons.map(\.accessibilityLabel), labels)
        XCTAssertEqual(buttons.map(\.accessibilityValue), [value, value])
    }

    @MainActor
    func test_accessibilityValue_countsTheSizesFromTheSmallest() {
        let smallest = accessibilityElements(of: FontSizeStepper(label: "", fontSize: .constant(.xSmall)))
        let largest = accessibilityElements(of: FontSizeStepper(label: "", fontSize: .constant(.accessibility5)))

        XCTAssertEqual(smallest.first?.accessibilityValue, lFormat("menu.fontSize.position", 1, 12))
        XCTAssertEqual(largest.first?.accessibilityValue, lFormat("menu.fontSize.position", 12, 12))
    }

    // MARK: Touch target

    @MainActor
    func test_buttons_coverTheWholeControl() {
        let stepper = FontSizeStepper(label: "", fontSize: .constant(.medium))
        let size = UIHostingController(rootView: stepper).sizeThatFits(in: CGSize(width: 300, height: 1000))

        let buttons = accessibilityElements(of: stepper.frame(width: 300))

        XCTAssertEqual(buttons.count, 2)
        for button in buttons {
            XCTAssertEqual(button.accessibilityFrame.height, size.height, accuracy: 0.5)
            XCTAssertEqual(button.accessibilityFrame.width, 150, accuracy: 1)
        }
    }

    func test_touchShape_reachesPastAShortControlTo44Points() {
        let control = CGRect(x: 0, y: 0, width: 150, height: 38)

        XCTAssertEqual(MinimumHeightRectangle().path(in: control).boundingRect, CGRect(x: 0, y: -3, width: 150, height: 44))
    }

    func test_touchShape_matchesATallControl() {
        let control = CGRect(x: 0, y: 0, width: 150, height: 60)

        XCTAssertEqual(MinimumHeightRectangle().path(in: control).boundingRect, control)
    }

    // MARK: Private

    @MainActor
    private func accessibilityElements(of view: some View) -> [NSObject] {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        window.rootViewController = UIHostingController(rootView: view)
        window.makeKeyAndVisible()
        defer { window.isHidden = true }
        window.layoutIfNeeded()
        return accessibilityElements(in: window)
    }

    @MainActor
    private func accessibilityElements(in object: NSObject) -> [NSObject] {
        if object.isAccessibilityElement {
            return [object]
        }
        let children = object.accessibilityElements as? [NSObject] ?? (object as? UIView)?.subviews ?? []
        return children.flatMap { accessibilityElements(in: $0) }
    }
}
