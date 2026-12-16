//
//  SearchIndexTests.swift
//
//
//  Created by Mohamed Afifi on 2026-12-06.
//

import GRDB
import QuranKit
import XCTest
@testable import VerseTextPersistence

final class SearchIndexTests: XCTestCase {
    override func tearDown() {
        try? FileManager.default.removeItem(at: directory)
        try? FileManager.default.removeItem(at: source)
        super.tearDown()
    }

    func testRebuildsWhenItsSourceChanges() async throws {
        try writeSource("first verse", modified: Date(timeIntervalSince1970: 1))
        let firstResults = try await search("first")

        try writeSource("second verse", modified: Date(timeIntervalSince1970: 2))
        let secondResults = try await search("second")

        XCTAssertEqual(firstResults.map(\.text), ["first verse"])
        XCTAssertEqual(secondResults.map(\.text), ["second verse"])
        XCTAssertEqual(try indexes(), [try SearchIndex.url(for: source, in: directory).lastPathComponent])
    }

    func testReplacesIndexesOfOlderVersions() async throws {
        try writeSource("verse", modified: Date(timeIntervalSince1970: 1))
        let current = try SearchIndex.url(for: source, in: directory)
        let older = current.deletingLastPathComponent()
            .appendingPathComponent(current.lastPathComponent.replacingOccurrences(of: "v\(SearchIndex.version)-", with: "v0-"))
        try FileManager.default.createDirectory(at: older.deletingLastPathComponent(), withIntermediateDirectories: true)
        FileManager.default.createFile(atPath: older.path, contents: Data())

        let results = try await search("verse")

        XCTAssertEqual(results.map(\.text), ["verse"])
        XCTAssertEqual(try indexes(), [current.lastPathComponent])
    }

    func testConcurrentSearchesShareOneIndex() async throws {
        try writeSource("verse", modified: Date(timeIntervalSince1970: 1))

        let counts = try await withThrowingTaskGroup(of: Int.self) { group in
            for _ in 0 ..< 4 {
                group.addTask { try await self.search("verse").count }
            }
            return try await group.reduce(into: []) { $0.append($1) }
        }

        XCTAssertEqual(counts, [1, 1, 1, 1])
        XCTAssertEqual(try indexes().count, 1)
    }

    func testRebuildsAnUnreadableIndex() async throws {
        try writeSource("verse", modified: Date(timeIntervalSince1970: 1))
        let index = try SearchIndex.url(for: source, in: directory)
        try FileManager.default.createDirectory(at: index.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("not a database".utf8).write(to: index)

        let fallbackResults = try await search("verse")
        let rebuiltResults = try await search("verse")

        XCTAssertEqual(fallbackResults.map(\.text), ["verse"])
        XCTAssertEqual(rebuiltResults.map(\.text), ["verse"])
        XCTAssertEqual(try Data(contentsOf: index).prefix(15), Data("SQLite format 3".utf8))
    }

    func testSearchesTheSourceWhenTheIndexCannotBeBuilt() async throws {
        try writeSource("Verse", modified: Date(timeIntervalSince1970: 1))
        FileManager.default.createFile(atPath: directory.path, contents: Data()) // Blocks the index folder.

        let results = try await search("verse")
        let persistence = GRDBTranslationVerseTextPersistence(fileURL: source, searchIndexDirectory: directory)
        let autocompletions = try await persistence.autocomplete(term: "ver")

        XCTAssertEqual(results.map(\.text), ["Verse"])
        XCTAssertEqual(autocompletions, ["Verse"])
    }

    func testAutocompleteDoesNotWaitForTheIndex() async throws {
        try writeSource("verse", modified: Date(timeIntervalSince1970: 1))
        let persistence = GRDBTranslationVerseTextPersistence(fileURL: source, searchIndexDirectory: directory)

        let autocompletions = try await persistence.autocomplete(term: "ver")

        XCTAssertEqual(autocompletions, ["verse"])
        XCTAssertNil(SearchIndex.builtURL(for: source, in: directory))
    }

    func testDropsAnIndexItCannotQuery() async throws {
        try writeSource("verse", modified: Date(timeIntervalSince1970: 1))
        let index = try SearchIndex.url(for: source, in: directory)
        try FileManager.default.createDirectory(at: index.deletingLastPathComponent(), withIntermediateDirectories: true)
        try await DatabaseQueue(path: index.path).write { db in
            try db.execute(sql: "CREATE TABLE verses(sura, ayah, text, normalized)")
        }
        let persistence = GRDBTranslationVerseTextPersistence(fileURL: source, searchIndexDirectory: directory)

        let autocompletions = try await persistence.autocomplete(term: "ver")

        XCTAssertEqual(autocompletions, ["verse"])
        XCTAssertNil(SearchIndex.builtURL(for: source, in: directory))
    }

    // MARK: Private

    private let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    private let source = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).db")

    private func search(_ term: String) async throws -> [(verse: AyahNumber, text: String)] {
        let persistence = GRDBTranslationVerseTextPersistence(fileURL: source, searchIndexDirectory: directory)
        return try await persistence.search(for: term, quran: .hafsMadani1405)
    }

    private func writeSource(_ text: String, modified: Date) throws {
        try? FileManager.default.removeItem(at: source)
        let database = try DatabaseQueue(path: source.path)
        try database.write { db in
            try db.execute(sql: "CREATE VIRTUAL TABLE verses USING fts3(sura INTEGER, ayah INTEGER, text TEXT)")
            try db.execute(sql: "INSERT INTO verses(sura, ayah, text) VALUES (1, 1, ?)", arguments: [text])
        }
        try database.close()
        try FileManager.default.setAttributes([.modificationDate: modified], ofItemAtPath: source.path)
    }

    private func indexes() throws -> [String] {
        try FileManager.default.contentsOfDirectory(atPath: SearchIndex.directory(for: source, in: directory).path)
    }
}
