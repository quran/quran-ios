//
//  NoorValueRowLabelLayoutTests.swift
//

import SwiftUI
import XCTest
@testable import NoorUI

@MainActor
final class NoorValueRowLabelLayoutTests: XCTestCase {
    /// Audio Options drew "Playback Speed" with its second word centered under the first.
    func test_wrappedTitle_startsItsLinesAtTheLeadingEdgeInsideAMenuLabel() throws {
        guard #available(iOS 17.0, *) else { return }
        // Wide enough for the title's longer word alone, so the title wraps between its words.
        let width = EnglishLayout.fittingSize(
            Text("Playback").font(.body),
            width: .greatestFiniteMagnitude,
            accessibility
        ).width + 1
        let label = NoorValueRowLabel(title: "Playback Speed", image: nil) {
            Text("1×")
        }

        let ink = try TextInk(
            rendering: EnglishLayout.pinned(
                // Menus center their labels' text this way.
                label.multilineTextAlignment(.center),
                accessibility
            ),
            width: width
        )

        XCTAssertEqual(ink.lines.count, 3, "Expected two title lines and the value")
        let titleStarts = ink.lines.prefix(2).compactMap { $0.blobs.first?.minX }
        XCTAssertEqual(titleStarts.count, 2)
        // In pixels, at three per point. Letters' side bearings differ.
        XCTAssertEqual(Double(titleStarts[0]), Double(titleStarts[1]), accuracy: 12)
    }

    // MARK: Private

    private let accessibility = DynamicTypeSize.accessibility3
}
