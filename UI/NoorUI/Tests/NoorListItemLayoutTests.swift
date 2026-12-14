//
//  NoorListItemLayoutTests.swift
//
//
//  Created by Mohamed Afifi on 2026-09-27.
//

import NoorFont
import QuranKit
import SwiftUI
import UIKit
import XCTest
@testable import NoorUI

final class NoorListItemLayoutTests: XCTestCase {
    @MainActor
    func test_textAccessory_doesNotWrapSuraTitleThatFits() {
        if UIFont(name: "icomoon", size: 20) == nil {
            FontName.registerFonts()
        }
        let sura = Quran.hafsMadani1405.suras[28]
        let title: MultipartText = "\(sura.localizedSuraNumber). \(sura: sura, nameStyle: .decorated)"
        let subtitle = NoorListItem.Subtitle(text: "The Spider · Makki · 69 verses", location: .bottom)

        let heightWithAccessory = fittingHeight(
            NoorListItem(title: title, subtitle: subtitle, accessory: .text("396"))
        )
        let heightWithoutAccessory = fittingHeight(
            NoorListItem(title: title, subtitle: subtitle)
        )

        XCTAssertEqual(heightWithAccessory, heightWithoutAccessory, accuracy: 1)
    }

    @MainActor
    func test_trailingSubtitle_staysBesideTitleAtRegularSizes() {
        let rowHeight = fittingHeight(
            NoorListItem(
                title: "App Icon",
                subtitle: .init(text: "QuranEngine", location: .trailing),
                accessory: .disclosureIndicator
            ),
            dynamicTypeSize: .large
        )
        let titleHeight = fittingHeight(
            NoorListItem(title: "App Icon", accessory: .disclosureIndicator),
            dynamicTypeSize: .large
        )

        XCTAssertEqual(rowHeight, titleHeight, accuracy: 1)
    }

    @MainActor
    func test_trailingSubtitle_movesUnderTitleAtAccessibilitySizes() {
        let title: MultipartText = "App Icon"
        let value: MultipartText = "QuranEngine Nightfall"

        let rowHeight = fittingHeight(
            NoorListItem(
                title: title,
                subtitle: .init(text: value, location: .trailing),
                accessory: .disclosureIndicator
            ),
            dynamicTypeSize: .accessibility5
        )
        // Each text wraps as it would with the row to itself: neither squeezes the other.
        let titleHeight = fittingHeight(
            NoorListItem(title: title, accessory: .disclosureIndicator),
            dynamicTypeSize: .accessibility5
        )
        let valueHeight = fittingHeight(
            NoorListItem(title: value, accessory: .disclosureIndicator),
            dynamicTypeSize: .accessibility5
        )

        // Allow for the VStack spacing between the texts, which grows with the text size.
        XCTAssertEqual(rowHeight, titleHeight + valueHeight, accuracy: titleHeight / 2)
    }

    @MainActor
    func test_pageNumberAccessory_staysBesideTitleAtAccessibilitySizes() {
        let rowHeight = fittingHeight(
            NoorListItem(title: "Yusuf", accessory: .text("235")),
            dynamicTypeSize: .accessibility5
        )
        let titleHeight = fittingHeight(
            NoorListItem(title: "Yusuf"),
            dynamicTypeSize: .accessibility5
        )

        XCTAssertEqual(rowHeight, titleHeight, accuracy: 1)
    }

    @MainActor
    func test_subheadingReference_wrapsBesidePageNumberAtAccessibilitySizes() {
        guard #available(iOS 17.0, *) else { return }
        let ayah = Quran.hafsMadani1405.suras[17].verses[53]
        let width: CGFloat = 345
        let row = NoorListItem(subheading: "\(ayah: ayah)", title: "Page 300", accessory: .text("300"))
            .environment(\.locale, Locale(identifier: "en"))
            .environment(\.dynamicTypeSize, .accessibility5)
            .typesettingLanguage(Locale.Language(identifier: "en"))

        let size = UIHostingController(rootView: row)
            .sizeThatFits(in: CGSize(width: width, height: CGFloat.greatestFiniteMagnitude))

        XCTAssertLessThanOrEqual(size.width, width)
    }

    @MainActor
    func test_trailingSubtitleUnderPretitle_sharesTheTitleLineWhenItFits() {
        guard #available(iOS 16.0, *) else { return }
        let pretitle: MultipartText = "Pretitle"

        let rowHeight = fittingHeight(
            NoorListItem(rightPretitle: pretitle, title: "Al-Fatihah 1:5", subtitle: .init(text: "now", location: .trailing))
        )
        let withoutDate = fittingHeight(NoorListItem(rightPretitle: pretitle, title: "Al-Fatihah 1:5"))

        XCTAssertEqual(rowHeight, withoutDate, accuracy: 1)
    }

    @MainActor
    func test_trailingSubtitleUnderPretitle_movesUnderTheTitleWhenTheyDontFit() {
        let pretitle: MultipartText = "Pretitle"
        let title: MultipartText = "Al-Mumtahanah 60:1 · Page 549"

        let rowHeight = fittingHeight(
            NoorListItem(rightPretitle: pretitle, title: title, subtitle: .init(text: "3 weeks ago", location: .trailing))
        )
        let withoutDate = fittingHeight(NoorListItem(rightPretitle: pretitle, title: title))
        let dateHeight = fittingHeight(NoorListItem(title: "3 weeks ago"))

        // The title keeps its line, and the date adds a line under it.
        XCTAssertEqual(rowHeight, withoutDate + dateHeight, accuracy: dateHeight / 2)
    }

    @MainActor
    private func fittingHeight(_ content: some View, dynamicTypeSize: DynamicTypeSize = .large) -> CGFloat {
        let width: CGFloat = 345
        let controller = UIHostingController(
            rootView: content
                .frame(width: width)
                .environment(\.dynamicTypeSize, dynamicTypeSize)
        )
        return controller.sizeThatFits(
            in: CGSize(width: width, height: CGFloat.greatestFiniteMagnitude)
        ).height
    }
}
