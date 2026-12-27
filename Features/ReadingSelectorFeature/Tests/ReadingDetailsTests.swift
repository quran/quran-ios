//
//  ReadingDetailsTests.swift
//

import AccessibilityTestSupport
import Localization
import SwiftUI
import UIKit
import XCTest
@testable import ReadingSelectorFeature

@MainActor
final class ReadingDetailsTests: XCTestCase {
    // MARK: Internal

    func test_bars_haveCloseTitleAndOneButtonThatSetsTheMushaf() {
        let hosted = show()
        defer { hosted.close() }

        let buttons = hosted.elements.filter { $0.accessibilityTraits.contains(.button) }
        let headers = hosted.elements.filter { $0.accessibilityTraits.contains(.header) }

        XCTAssertEqual(Set(buttons.map(\.accessibilityLabel)), [l("button.close"), l("reading.selector.selectMushaf.long")])
        XCTAssertEqual(buttons.count, 2)
        XCTAssertEqual(headers.map(\.accessibilityLabel), [reading.title])
    }

    /// Shrinking keeps the title's proportions, but cutting it off keeps only its height.
    func test_titleTooLongForTheBar_shrinksInsteadOfBeingCutOff() throws {
        let title = "حفص، مصحف المدينة المنورة النمطي، ١٤٠٥هـ"
        let fullSize = UIHostingController(rootView: Text(title).font(.headline).fixedSize())
            .sizeThatFits(in: CGSize(width: 1000, height: 1000))
        // A narrow window, so a cut-off title loses far more of its proportions than the tolerance.
        let hosted = show(title: title, width: 340)
        defer { hosted.close() }

        let size = try XCTUnwrap(hosted.elements.first { $0.accessibilityTraits.contains(.header) }).accessibilityFrame.size

        XCTAssertLessThan(size.width, fullSize.width - 20)
        XCTAssertEqual(size.width / size.height, fullSize.width / fullSize.height, accuracy: 1)
    }

    // MARK: Private

    private let reading = ReadingInfoTestData.readings[0]

    private func show(title: String? = nil, width: CGFloat = 390) -> HostedAccessibilityElements {
        let reading = ReadingInfo(
            value: reading.value,
            title: title ?? reading.title,
            description: reading.description,
            properties: reading.properties,
            tags: reading.tags
        )
        let details = ReadingDetails(
            reading: reading,
            imageView: Color.clear.frame(height: 400),
            useAction: {},
            closeAction: {}
        )
        let hosted = HostedAccessibilityElements(details, width: width)
        // The navigation view adds its bar items after its first layout.
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.3))
        return hosted
    }
}
