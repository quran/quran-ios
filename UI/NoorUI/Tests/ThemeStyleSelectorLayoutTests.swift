//
//  ThemeStyleSelectorLayoutTests.swift
//

import SwiftUI
import UIKit
import XCTest
@testable import NoorUI

@MainActor
final class ThemeStyleSelectorLayoutTests: XCTestCase {
    /// Square tiles, so the grid's height tells how many fit a row.
    func test_tiles_keepTheirWidthAtStandardSizes() {
        for size in [DynamicTypeSize.xSmall, .xxLarge, .xxxLarge] {
            XCTAssertEqual(gridHeight(size), gridHeight(.large), "\(size)")
        }
    }

    func test_tiles_widenAtAccessibilitySizes() {
        XCTAssertGreaterThan(gridHeight(.accessibility1), gridHeight(.large))
    }

    // MARK: Private

    private func gridHeight(_ size: DynamicTypeSize) -> CGFloat {
        let selector = ThemeStyleSelector(selectedStyle: .constant(.paper))
            .environment(\.dynamicTypeSize, size)
        return UIHostingController(rootView: selector)
            .sizeThatFits(in: CGSize(width: 370, height: CGFloat.greatestFiniteMagnitude))
            .height
    }
}
