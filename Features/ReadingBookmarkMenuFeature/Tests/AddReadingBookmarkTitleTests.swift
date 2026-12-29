//
//  AddReadingBookmarkTitleTests.swift
//

import UIKit
import XCTest
@testable import ReadingBookmarkMenuFeature

@MainActor
final class AddReadingBookmarkTitleTests: XCTestCase {
    /// Before iOS 26, the title grew under the sheet's grabber.
    func test_title_atEveryStandardTextSize_isNoTallerThanAtTheDefaultSize() {
        let defaultHeight = titleHeight(at: .large)

        for textSize in standardTextSizes {
            XCTAssertLessThanOrEqual(titleHeight(at: textSize), defaultHeight, textSize.rawValue)
        }
    }

    // MARK: Private

    private let standardTextSizes: [UIContentSizeCategory] = [
        .extraSmall,
        .small,
        .medium,
        .large,
        .extraLarge,
        .extraExtraLarge,
        .extraExtraExtraLarge,
    ]

    private func titleHeight(at textSize: UIContentSizeCategory) -> CGFloat {
        AddReadingBookmarkViewController.titleView(
            firstLine: "New Reading Bookmark",
            secondLine: "Al-Baqarah, Ayah 255",
            compatibleWith: UITraitCollection(preferredContentSizeCategory: textSize)
        ).intrinsicContentSize.height
    }
}
