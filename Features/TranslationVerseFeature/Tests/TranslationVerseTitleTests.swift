//
//  TranslationVerseTitleTests.swift
//

import UIKit
import XCTest
@testable import TranslationVerseFeature

@MainActor
final class TranslationVerseTitleTests: XCTestCase {
    /// The sura name was drawn under the sheet's grabber.
    func test_title_atTheLargestStandardTextSize_fitsTheNavigationBarBeforeIOS26() throws {
        if #available(iOS 26.0, *) { throw XCTSkip("The bar is taller from iOS 26") }
        let navigationController = UINavigationController(rootViewController: UIViewController())
        navigationController.view.layoutIfNeeded()

        // The system font, because `preferredFont` lines are taller on devices with Arabic among their languages.
        let firstLineFont = UIFont.systemFont(ofSize: largestFirstLinePointSize)
        let secondLineFont = TranslationVerseViewController.secondLineFont(compatibleWith: largestStandardTextSize)

        XCTAssertLessThanOrEqual(
            firstLineFont.lineHeight + secondLineFont.lineHeight,
            navigationController.navigationBar.bounds.height
        )
    }

    func test_secondLine_atTheLargestStandardTextSize_isTheFirstLinesSizeFromIOS26() throws {
        guard #available(iOS 26.0, *) else { throw XCTSkip("The bar is shorter before iOS 26") }

        let secondLineFont = TranslationVerseViewController.secondLineFont(compatibleWith: largestStandardTextSize)

        XCTAssertEqual(secondLineFont.pointSize, largestFirstLinePointSize)
    }

    // MARK: Private

    private let largestStandardTextSize = UITraitCollection(preferredContentSizeCategory: .extraExtraExtraLarge)

    private var largestFirstLinePointSize: CGFloat {
        UIFont.preferredFont(forTextStyle: .subheadline, compatibleWith: largestStandardTextSize).pointSize
    }
}
