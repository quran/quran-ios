//
//  LegacyDataMigratorTests.swift
//
//
//  Created by Mohamed Afifi on 2026-09-27.
//

import AppMigrationFeature
import AppMigrator
import CoreDataPersistence
import CoreDataPersistenceTestSupport
import LegacyDataPersistence
import MobileCore
import MobileCoreTestSupport
import XCTest
@testable import LegacyDataMigration

final class LegacyDataMigratorTests: XCTestCase {
    // MARK: Internal

    override func setUp() async throws {
        try await super.setUp()
        try await database.reset()
        LegacyImportPreferences.reset()
        store = TemporaryCoreDataStore()
        stack = store.stack()
    }

    override func tearDown() async throws {
        stack = nil
        store = nil
        try await database.reset()
        LegacyImportPreferences.reset()
        try await super.tearDown()
    }

    func test_execute_importsLegacyData() async throws {
        try stack.write { context in
            let note = context.newNote("Legacy note", modifiedOn: 1)
            note.addToVerses(context.newVerse(sura: 1, ayah: 1))
        }

        await makeMigrator().execute(update: .update(from: "3.0.0", to: "3.1.0"))

        let notes = try await storedNotes()
        XCTAssertEqual(notes.map(\.body), ["Legacy note"])
    }

    /// What's New and the Bookmarks and Notes tabs read these once the app shows, so an update from 3.0
    /// must have recorded them by the time the migration returns.
    func test_execute_recordsWhatItBroughtOver_beforeTheAppShows() async throws {
        try stack.write { context in
            let note = context.newNote("Legacy note", modifiedOn: 1)
            note.addToVerses(context.newVerse(sura: 1, ayah: 1))
            _ = context.newPageBookmark(page: 2, mushafID: 0, modifiedOn: 1)
        }

        await makeMigrator().execute(update: .update(from: "3.0.2", to: "3.1.4"))

        XCTAssertTrue(LegacyImportPreferences.shared.hadPageBookmarks)
        XCTAssertTrue(LegacyImportPreferences.shared.hadHighlights)
    }

    func test_execute_recordsNothing_whenThereWasNothingToBringOver() async {
        await makeMigrator().execute(update: .update(from: "3.0.2", to: "3.1.4"))

        XCTAssertFalse(LegacyImportPreferences.shared.hadPageBookmarks)
        XCTAssertFalse(LegacyImportPreferences.shared.hadHighlights)
    }

    func test_execute_finishesWhenTheStoreStaysUnreadable() async throws {
        try store.corrupt()

        await makeMigrator().execute(update: .update(from: "3.0.0", to: "3.1.0"))

        let notes = try await storedNotes()
        XCTAssertEqual(notes, [])
    }

    // MARK: Private

    private let database = MobileSyncTestDatabase.shared
    private var store: TemporaryCoreDataStore!
    private var stack: CoreDataStack!

    private func makeMigrator() -> LegacyDataMigrator {
        let coordinator = LegacyDataImportCoordinator(
            reader: CoreDataLegacyDataReader(stack: stack),
            quranDataService: database.quranDataService
        )
        return LegacyDataMigrator(coordinator: coordinator, retryDelay: 0)
    }

    private func storedNotes() async throws -> [MobileSyncNote] {
        let iterator = database.quranDataService.notesSequence().makeAsyncIterator()
        return try await iterator.next() ?? []
    }
}
