//
//  QuranSuraBannerNameTests.swift
//

import NoorFont
import QuranKit
import SwiftUI
import UIKit
import XCTest
@testable import NoorUI

@MainActor
final class QuranSuraBannerNameTests: XCTestCase {
    override func setUp() async throws {
        try await super.setUp()
        if UIFont(name: "icomoon", size: 20) == nil {
            FontName.registerFonts()
        }
    }

    /// The banner frame doesn't grow with the text, so the name must stop growing too.
    func test_name_stopsGrowingPastThePageChromeTextSize() {
        let sura = Quran.hafsMadani1405.suras[0]
        let maximum = ContentDimension.maximumPageChromeTextSize

        XCTAssertGreaterThan(size(sura, maximum).height, size(sura, .large).height)
        XCTAssertEqual(size(sura, .accessibility5), size(sura, maximum))
    }

    // MARK: Private

    private func size(_ sura: Sura, _ dynamicTypeSize: DynamicTypeSize) -> CGSize {
        let name = QuranSuraBannerName(sura: sura)
            .environment(\.locale, Locale(identifier: "en"))
            .environment(\.dynamicTypeSize, dynamicTypeSize)
        return UIHostingController(rootView: name)
            .sizeThatFits(in: CGSize(width: CGFloat.greatestFiniteMagnitude, height: .greatestFiniteMagnitude))
    }
}
