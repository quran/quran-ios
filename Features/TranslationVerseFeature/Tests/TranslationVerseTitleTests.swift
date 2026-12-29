//
//  TranslationVerseTitleTests.swift
//

import NoorUI
import UIKit
import UIx
import XCTest
@testable import TranslationVerseFeature

@MainActor
final class TranslationVerseTitleTests: XCTestCase {
    /// The sura name was drawn under the sheet's grabber.
    func test_title_atTheLargestStandardTextSize_fitsTheNavigationBarBeforeIOS26() throws {
        if #available(iOS 26.0, *) { throw XCTSkip("The bar is taller from iOS 26") }
        guard #available(iOS 17.0, *) else { throw XCTSkip("The typesetting language can't be set before iOS 17") }

        // Arabic lines are taller, also around English text when Arabic is among the device's languages.
        for language in ["en", "ar"] {
            let title = title(at: .extraExtraExtraLarge)
            let viewController = UIViewController()
            viewController.navigationItem.titleView = title
            let navigationController = UINavigationController(rootViewController: viewController)
            let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
            defer { window.isHidden = true }
            window.traitOverrides.typesettingLanguage = Locale.Language(identifier: language)
            window.rootViewController = navigationController
            window.isHidden = false
            window.layoutIfNeeded()

            XCTAssertLessThanOrEqual(
                title.intrinsicContentSize.height,
                navigationController.navigationBar.bounds.height,
                language
            )
        }
    }

    func test_title_atTheLargestStandardTextSize_isNoTallerThanAtTheDefaultSizeBeforeIOS26() throws {
        if #available(iOS 26.0, *) { throw XCTSkip("The bar is taller from iOS 26") }

        XCTAssertLessThanOrEqual(
            title(at: .extraExtraExtraLarge).intrinsicContentSize.height,
            title(at: .large).intrinsicContentSize.height
        )
    }

    func test_title_atTheLargestStandardTextSize_growsToItFromIOS26() throws {
        guard #available(iOS 26.0, *) else { throw XCTSkip("The bar is shorter before iOS 26") }

        let title = title(at: .extraExtraExtraLarge)

        let largest = UIFont.preferredFont(
            forTextStyle: .subheadline,
            compatibleWith: UITraitCollection(preferredContentSizeCategory: .extraExtraExtraLarge)
        ).pointSize
        let firstLineFont = title.firstLineAttributedText?.attribute(.font, at: 0, effectiveRange: nil) as? UIFont
        XCTAssertEqual(try XCTUnwrap(firstLineFont).pointSize, largest, accuracy: 0.01)
        XCTAssertEqual(title.secondLineFont.pointSize, largest, accuracy: 0.01)
    }

    // MARK: Private

    private func title(at textSize: UIContentSizeCategory) -> TwoLineNavigationTitleView {
        TranslationVerseViewController.titleView(
            firstLine: "Al-Baqarah",
            secondLine: "Ayah 255",
            compatibleWith: UITraitCollection(preferredContentSizeCategory: textSize)
        )
    }
}
