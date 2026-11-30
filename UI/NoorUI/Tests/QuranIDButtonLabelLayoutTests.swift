//
//  QuranIDButtonLabelLayoutTests.swift
//

import SwiftUI
import UIKit
import XCTest
@testable import NoorUI

@MainActor
final class QuranIDButtonLabelLayoutTests: XCTestCase {
    func test_regularSize_keepsTheMarkBesideTheTitleInACapsule() {
        guard #available(iOS 17.0, *) else { return }
        let size = fittingSize(QuranIDButtonLabel(title, style: .adaptive), .large, width: phoneWidth)

        // The 36 pt mark and its 6 pt insets set the capsule's height.
        XCTAssertEqual(size.height, 48, accuracy: 1)
    }

    /// The mark beside the title used to leave the title one or two letters wide on a phone.
    func test_accessibilitySize_givesTheTitleThePhoneWidth() {
        guard #available(iOS 17.0, *) else { return }
        let label = fittingSize(QuranIDButtonLabel(title, style: .adaptive), .accessibility5, width: phoneWidth)
        let line = fittingSize(titleText, .accessibility5, width: .greatestFiniteMagnitude).height
        // Leaves 40 pt a side for the button's padding.
        let fullWidthTitle = fittingSize(titleText, .accessibility5, width: phoneWidth - 80).height

        XCTAssertLessThanOrEqual(label.width, phoneWidth)
        // The mark, the spacing and the padding take less than two lines.
        XCTAssertLessThanOrEqual(label.height, fullWidthTitle + 2 * line)
    }

    func test_accessibilitySize_keepsTheMarkBesideATitleThatFitsOnOneLine() {
        guard #available(iOS 17.0, *) else { return }
        let label = fittingSize(QuranIDButtonLabel(title, style: .adaptive), .accessibility5, width: 1000)
        let line = fittingSize(titleText, .accessibility5, width: .greatestFiniteMagnitude).height

        XCTAssertLessThan(label.height, 2 * line)
    }

    func test_accessibilitySize_stopsTheMarkGrowing() {
        guard #available(iOS 17.0, *) else { return }
        let atMaximum = fittingSize(QuranIDButtonLabel(title, style: .adaptive), .xxxLarge, width: 1000)
        let atLargest = fittingSize(QuranIDButtonLabel(title, style: .adaptive), .accessibility5, width: 1000)
        let lineGrowth = fittingSize(titleText, .accessibility5, width: .greatestFiniteMagnitude).height
            - fittingSize(titleText, .xxxLarge, width: .greatestFiniteMagnitude).height

        // Only the title grows past xxxLarge, not the mark beside it.
        XCTAssertLessThanOrEqual(atLargest.height - atMaximum.height, lineGrowth + 1)
    }

    // MARK: Private

    private let title = "Sign in with Quran ID"
    /// An iPhone 15's width less the Settings card's margins.
    private let phoneWidth: CGFloat = 345

    private var titleText: some View {
        Text(title).font(.headline.weight(.medium))
    }

    @available(iOS 17.0, *)
    private func fittingSize(_ view: some View, _ dynamicTypeSize: DynamicTypeSize, width: CGFloat) -> CGSize {
        let pinned = view
            .environment(\.locale, Locale(identifier: "en"))
            .environment(\.dynamicTypeSize, dynamicTypeSize)
            .typesettingLanguage(Locale.Language(identifier: "en"))
        return UIHostingController(rootView: pinned)
            .sizeThatFits(in: CGSize(width: width, height: .greatestFiniteMagnitude))
    }
}
