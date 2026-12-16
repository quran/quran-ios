//
//  FontSizeDynamicTypeTests.swift
//

import QuranText
import SwiftUI
import XCTest
@testable import NoorUI

final class FontSizeDynamicTypeTests: XCTestCase {
    func test_atTheDefaultSystemSize_picksTheInAppSize() {
        for fontSize in FontSize.allCases {
            XCTAssertEqual(fontSize.dynamicTypeSize(relativeTo: .large), fontSize.dynamicTypeSize, "\(fontSize)")
        }
    }

    func test_followsTheSystemSizeIntoAccessibilitySizes() {
        XCTAssertEqual(FontSize.large.dynamicTypeSize(relativeTo: .accessibility5), .accessibility5)
        XCTAssertEqual(FontSize.large.dynamicTypeSize(relativeTo: .xxxLarge), .xxxLarge)
        XCTAssertEqual(FontSize.medium.dynamicTypeSize(relativeTo: .accessibility3), .accessibility2)
        XCTAssertEqual(FontSize.xLarge.dynamicTypeSize(relativeTo: .small), .medium)
    }

    func test_staysWithinTheDynamicTypeSizes() {
        XCTAssertEqual(FontSize.accessibility5.dynamicTypeSize(relativeTo: .accessibility5), .accessibility5)
        XCTAssertEqual(FontSize.xSmall.dynamicTypeSize(relativeTo: .xSmall), .xSmall)
    }
}
