//
//  AyahRangePickerLayoutTests.swift
//

import NoorUI
import QuranKit
import SwiftUI
import UIKit
import XCTest
@testable import AdvancedAudioOptionsFeature

@MainActor
final class AyahRangePickerLayoutTests: XCTestCase {
    /// "Al-Baqarah 2:141" made its row wider than the list, which cut off the row's icon and chevron.
    func test_wideReference_staysWithinTheRowAtAccessibilitySizes() {
        guard #available(iOS 17.0, *) else { return }
        let rowWidth: CGFloat = 345

        for size in [DynamicTypeSize.accessibility3, .accessibility5] {
            XCTAssertLessThanOrEqual(fittingSize(picker, size, width: rowWidth).width, rowWidth, "at \(size)")
        }
    }

    func test_wideReference_keepsItsLineAtNormalSizes() {
        guard #available(iOS 17.0, *) else { return }
        let reference: MultipartText = "\(ayah: ayah)"

        for size in [DynamicTypeSize.large, .xxxLarge] {
            let referenceWidth = fittingSize(
                reference.view(ofSize: .body, allowsWrapping: false),
                size,
                width: .greatestFiniteMagnitude
            ).width

            // No room for the icon and chevron beside the reference: a reference that wrapped would make some.
            let row = fittingSize(picker, size, width: referenceWidth)

            XCTAssertGreaterThan(row.width, referenceWidth + 1, "at \(size)")
        }
    }

    // MARK: Private

    private let ayah = Quran.hafsMadani1405.suras[1].verses[140]

    private var picker: some View {
        VStack {
            AyahRangePicker(
                fromVerse: ayah,
                toVerse: ayah,
                updateFromVerseTo: { _ in },
                updateToVerseTo: { _ in }
            )
        }
        .noorListIconColumn()
    }

    /// Fixes the locale, typesetting language, and text size, so widths don't move with simulator settings.
    @available(iOS 17.0, *)
    private func fittingSize(_ content: some View, _ dynamicTypeSize: DynamicTypeSize, width: CGFloat) -> CGSize {
        let pinned = content
            .environment(\.locale, Locale(identifier: "en-CA"))
            .dynamicTypeSize(dynamicTypeSize)
            .typesettingLanguage(Locale.Language(identifier: "en"))
        return UIHostingController(rootView: pinned)
            .sizeThatFits(in: CGSize(width: width, height: .greatestFiniteMagnitude))
    }
}
