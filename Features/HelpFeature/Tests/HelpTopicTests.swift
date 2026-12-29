//
//  HelpTopicTests.swift
//

import XCTest
@testable import HelpFeature

final class HelpTopicTests: XCTestCase {
    /// A topic the app names has to be a page the help center has, or the link opens "This page does not exist".
    func test_topics_areThePagesOfTheHelpCenter() throws {
        let folder = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // Tests
            .deletingLastPathComponent() // HelpFeature
            .deletingLastPathComponent() // Features
            .deletingLastPathComponent() // The repository
            .appendingPathComponent("Help/content/topics", isDirectory: true)
        let pages = try FileManager.default.contentsOfDirectory(atPath: folder.path)
            .filter { $0.hasSuffix(".md") }
            .map { String($0.dropLast(3)) }

        XCTAssertEqual(Set(HelpTopic.allCases.map(\.rawValue)), Set(pages))
    }
}
