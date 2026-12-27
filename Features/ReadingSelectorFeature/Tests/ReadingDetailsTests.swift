//
//  ReadingDetailsTests.swift
//

import Localization
import SwiftUI
import UIKit
import XCTest
@testable import ReadingSelectorFeature

@MainActor
final class ReadingDetailsTests: XCTestCase {
    // MARK: Internal

    override func tearDown() async throws {
        window.isHidden = true
        try await super.tearDown()
    }

    func test_bars_haveCloseTitleAndOneButtonThatSetsTheMushaf() {
        show()

        let buttons = elements.filter { $0.accessibilityTraits.contains(.button) }
        let headers = elements.filter { $0.accessibilityTraits.contains(.header) }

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
        window.frame.size.width = 340
        show(title: title)

        let size = try XCTUnwrap(elements.first { $0.accessibilityTraits.contains(.header) }).accessibilityFrame.size

        XCTAssertLessThan(size.width, fullSize.width - 20)
        XCTAssertEqual(size.width / size.height, fullSize.width / fullSize.height, accuracy: 1)
    }

    // MARK: Private

    private let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
    private let reading = ReadingInfoTestData.readings[0]

    private var elements: [NSObject] { elements(in: window) }

    private func show(title: String? = nil) {
        let reading = ReadingInfo(
            value: reading.value,
            title: title ?? reading.title,
            description: reading.description,
            properties: reading.properties,
            tags: reading.tags
        )
        window.rootViewController = UIHostingController(rootView: ReadingDetails(
            reading: reading,
            imageView: Color.clear.frame(height: 400),
            useAction: {},
            closeAction: {}
        ))
        window.makeKeyAndVisible()
        // The navigation view adds its bar items after its first layout.
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.3))
    }

    private func elements(in object: NSObject) -> [NSObject] {
        if object.isAccessibilityElement {
            return [object]
        }
        let children = object.accessibilityElements as? [NSObject] ?? (object as? UIView)?.subviews ?? []
        return children.flatMap { elements(in: $0) }
    }
}
