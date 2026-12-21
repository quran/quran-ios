//
//  CoreDataLastPagePersistenceTests.swift
//
//
//  Created by Mohamed Afifi on 2023-05-30.
//

import CoreDataPersistence
import CoreDataPersistenceTestSupport
import QuranKit
import XCTest
@testable import LastPagePersistence

final class CoreDataLastPagePersistenceTests: XCTestCase {
    var persistence: CoreDataLastPagePersistence!
    var store: TemporaryCoreDataStore!
    var stack: CoreDataStack!

    override func setUp() {
        super.setUp()

        store = TemporaryCoreDataStore()
        stack = store.stack()
        persistence = CoreDataLastPagePersistence(stack: stack)
    }

    override func tearDown() {
        persistence = nil
        stack = nil
        store = nil
        super.tearDown()
    }

    func testRetrieveAllReturnsTheTenMostRecentPagesNewestFirst() async throws {
        try await insertLastPages((1 ... 11).map { (page: $0, mushaf: .madani1405, modifiedOn: TimeInterval($0)) })

        let lastPages = try await persistence.retrieveAll()

        XCTAssertEqual(lastPages.map(\.page.pageNumber), Array((2 ... 11).reversed()))
    }

    func testRetrieveAllKeepsEachPageMushaf() async throws {
        try await insertLastPages([
            (page: 300, mushaf: .madani1405, modifiedOn: 1),
            (page: 300, mushaf: .madani1440, modifiedOn: 2),
            (page: 300, mushaf: .indoPak, modifiedOn: 3),
        ])

        let lastPages = try await persistence.retrieveAll()

        XCTAssertEqual(lastPages.map(\.page.pageNumber), [300, 300, 300])
        XCTAssertEqual(lastPages.map(\.page.quran.pageMushaf), [.indoPak, .madani1440, .madani1405])
    }

    func testLastPagesIgnoreInvalidStoredPages() async throws {
        try await insertLastPages([(page: 605, mushaf: .madani1405, modifiedOn: 1)])

        let lastPages = try await persistence.retrieveAll()

        XCTAssertTrue(lastPages.isEmpty)
    }

    // MARK: Private

    /// Inserts on a private queue: these tests run off the main thread, where the view context isn't safe to use.
    private func insertLastPages(_ lastPages: [(page: Int, mushaf: QuranPageMushaf, modifiedOn: TimeInterval)]) async throws {
        let context = stack.newBackgroundContext()
        try await context.perform {
            for lastPage in lastPages {
                _ = context.newLastPage(page: Int32(lastPage.page), mushafID: lastPage.mushaf.rawValue, modifiedOn: lastPage.modifiedOn)
            }
            try context.save()
        }
    }
}
