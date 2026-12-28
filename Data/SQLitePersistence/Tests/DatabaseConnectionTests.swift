//
//  DatabaseConnectionTests.swift
//
//
//  Created by Mohamed Afifi on 2023-05-27.
//

import Combine
import GRDB
import XCTest
@testable import SQLitePersistence

class DatabaseConnectionTests: XCTestCase {
    // MARK: Internal

    override func setUp() {
        super.setUp()
        // Create a temporary file for the test database.
        testURL = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent(UUID().uuidString)
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: testURL)
        super.tearDown()
    }

    func test_creation() {
        let connection = DatabaseConnection(url: testURL)
        XCTAssertNotNil(connection)
        // Initially database file is not created.
        XCTAssertFalse(testURL.isReachable)
    }

    func test_readAndWrite() async throws {
        let connection = DatabaseConnection(url: testURL, readonly: false)
        try await connection.insertNames()

        XCTAssertTrue(testURL.isReachable)

        let names = try await connection.readNames()
        XCTAssertEqual(names, ["Alice"])
    }

    func test_readPublisher() async throws {
        let connection = DatabaseConnection(url: testURL, readonly: false)
        try await connection.createNamesTable()
        let publisher = try connection.namesPublisher()
        var cancellable: AnyCancellable?
        let values = AsyncThrowingStream<[String], Error> { continuation in
            cancellable = publisher.sink(
                receiveCompletion: { completion in
                    switch completion {
                    case .finished:
                        continuation.finish()
                    case .failure(let error):
                        continuation.finish(throwing: error)
                    }
                },
                receiveValue: { continuation.yield($0) }
            )
        }
        defer { cancellable?.cancel() }
        var iterator = values.makeAsyncIterator()

        try await assertNextNames([], from: &iterator)

        try await connection.insert(name: "Alice")
        try await assertNextNames(["Alice"], from: &iterator)

        try await connection.insert(name: "Bob")
        try await connection.insert(name: "Derek")
        try await assertNextNames(["Alice", "Bob", "Derek"], from: &iterator)

        try await connection.remove(name: "Bob")
        try await assertNextNames(["Alice", "Derek"], from: &iterator)
    }

    private func assertNextNames(
        _ expectedNames: [String],
        from iterator: inout AsyncThrowingStream<[String], Error>.Iterator,
        file: StaticString = #filePath,
        line: UInt = #line
    ) async throws {
        while let names = try await iterator.next() {
            if Set(expectedNames) == Set(names) {
                return
            }
        }
        XCTFail(
            "Publisher completed before delivering \(expectedNames)",
            file: file,
            line: line
        )
    }

    func test_sharing() async throws {
        let connection1 = DatabaseConnection(url: testURL, readonly: false)
        let connection2 = DatabaseConnection(url: testURL)
        try await connection1.insertNames()
        let names = try await connection2.readNames()
        XCTAssertEqual(names, ["Alice"])
    }

    func test_release() {
        var connection: DatabaseConnection? = DatabaseConnection(url: testURL)
        weak var weakConnection = connection
        connection = nil // should call deinit
        XCTAssertNil(weakConnection)
    }

    func test_corruption() async throws {
        // Simulate a database corruption manually.
        try "corrupted data".write(to: testURL, atomically: true, encoding: .utf8)

        let connection = DatabaseConnection(url: testURL)
        do {
            _ = try await connection.readNames()
            XCTFail("Expected an error")
        } catch {
            guard case .badFile? = error as? SQLitePersistence.PersistenceError else { return XCTFail("\(error)") }
        }

        // Database should be deleted because the error is SQLITE_NOTADB.
        XCTAssertFalse(testURL.isReachable)
    }

    func test_failingToOpenKeepsTheFile() async throws {
        // Opening a file without read permission fails with SQLITE_CANTOPEN.
        try Data().write(to: testURL)
        try FileManager.default.setAttributes([.posixPermissions: 0o000], ofItemAtPath: testURL.path)

        let connection = DatabaseConnection(url: testURL)
        do {
            _ = try await connection.readNames()
            XCTFail("Expected an error")
        } catch {
            guard case .badFile? = error as? SQLitePersistence.PersistenceError else { return XCTFail("\(error)") }
        }

        // The contents weren't read, so they may be good.
        XCTAssertTrue(testURL.isReachable)
    }

    func test_persistenceErrorThrownWhileReadingIsKept() async throws {
        let connection = DatabaseConnection(url: testURL, readonly: false)
        try await connection.createNamesTable()

        do {
            _ = try await connection.read { _ -> String in throw SQLitePersistence.PersistenceError.general("missing") }
            XCTFail("Expected an error")
        } catch {
            guard case .general(let message)? = error as? SQLitePersistence.PersistenceError else { return XCTFail("\(error)") }
            XCTAssertEqual(message, "missing")
        }
    }

    // MARK: Private

    private var testURL: URL!
}

private extension DatabaseConnection {
    func createNamesTable() async throws {
        try await write { db in
            try db.create(table: "test") { t in
                t.autoIncrementedPrimaryKey("id")
                t.column("name", .text)
            }
        }
    }

    func insertNames() async throws {
        try await createNamesTable()
        try await insert(name: "Alice")
    }

    func insert(name: String) async throws {
        try await write { db in
            try db.execute(sql: "INSERT INTO test (name) VALUES (?)", arguments: StatementArguments([name]))
        }
    }

    func remove(name: String) async throws {
        try await write { db in
            try db.execute(sql: "DELETE FROM test WHERE name = ?", arguments: [name])
        }
    }

    func namesPublisher() throws -> AnyPublisher<[String], Error> {
        try readPublisher { db in
            try String.fetchAll(db, sql: "SELECT name FROM test")
        }
    }

    func readNames() async throws -> [String] {
        try await read { db in
            try String.fetchAll(db, sql: "SELECT name FROM test")
        }
    }

    private func createNamesTable(in db: Database) throws {
        try db.create(table: "test", ifNotExists: true) { t in
            t.autoIncrementedPrimaryKey("id")
            t.column("name", .text)
        }
    }
}
