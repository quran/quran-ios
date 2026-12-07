//
//  SearchIndex.swift
//
//
//  Created by Mohamed Afifi on 2026-12-06.
//

import Foundation
import GRDB
import SQLitePersistence

/// A copy of a database's `verses` table with each verse's text passed through `searchNormalized()`.
///
/// Each source database gets a folder of its own, holding one index named after `version` and the
/// source file's size and modification date. A source that changes, or a new `version`, gets a new
/// index on its next search, and the older ones are deleted.
public enum SearchIndex {
    // MARK: Public

    public static let defaultDirectory = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("SearchIndex", isDirectory: true)

    /// The folder holding the indexes of `source`.
    public static func directory(for source: URL, in directory: URL = defaultDirectory) -> URL {
        directory.appendingPathComponent(source.lastPathComponent, isDirectory: true)
    }

    // MARK: Internal

    /// Bump whenever `searchNormalized()` or the index's layout changes, so every index is rebuilt.
    static let version = 2

    static func url(for source: URL, in directory: URL) throws -> URL {
        // Not `URL.resourceValues`, which caches them on the URL.
        let attributes = try FileManager.default.attributesOfItem(atPath: source.path)
        let size = attributes[.size] as? Int ?? 0
        let modified = Int(((attributes[.modificationDate] as? Date)?.timeIntervalSince1970 ?? 0) * 1000)
        return self.directory(for: source, in: directory)
            .appendingPathComponent("v\(version)-\(size)-\(modified).sqlite")
    }

    /// The index of `source`, if it's built.
    static func builtURL(for source: URL, in directory: URL) -> URL? {
        guard let url = try? url(for: source, in: directory), FileManager.default.fileExists(atPath: url.path) else {
            return nil
        }
        return url
    }
}

/// A build that already failed this session, so it isn't retried on every search.
struct SearchIndexUnavailable: Error {}

extension String {
    /// The index's columns for a verse's stored text: `normalized` for search, `words` for autocomplete.
    func searchIndexColumns() -> (normalized: String, words: String) {
        let text = decodingHTMLEntities()
        return (text.searchNormalized(), text.searchNormalized(splittingWordsAtPunctuation: true))
    }
}

/// Builds each index once, however many searches need it at the same time.
actor SearchIndexBuilder {
    // MARK: Internal

    static let shared = SearchIndexBuilder()

    func index(for source: URL, table: String, in directory: URL) async throws -> URL {
        let url = try SearchIndex.url(for: source, in: directory)
        if failedBuilds.contains(url) {
            throw SearchIndexUnavailable()
        }
        if let build = builds[url] {
            try await build.value
            return url
        }
        if FileManager.default.fileExists(atPath: url.path) {
            return url
        }

        let build = Task.detached(priority: .userInitiated) {
            try await Self.build(url, from: source, table: table, in: directory)
        }
        builds[url] = build
        defer { builds[url] = nil }
        do {
            try await build.value
        } catch {
            failedBuilds.insert(url)
            throw error
        }
        return url
    }

    // MARK: Private

    private var builds: [URL: Task<Void, Error>] = [:]
    private var failedBuilds: Set<URL> = []

    private static func build(_ url: URL, from source: URL, table: String, in directory: URL) async throws {
        let fileManager = FileManager.default
        let folder = url.deletingLastPathComponent()
        try fileManager.createDirectory(at: folder, withIntermediateDirectories: true)

        // Not a pooled `DatabaseConnection`, which may still read the file `source` replaced.
        var configuration = Configuration()
        configuration.readonly = true
        let rows = try await DatabaseQueue(path: source.path, configuration: configuration).read { db in
            try Row.fetchAll(db, SQLRequest<Row>("SELECT sura, ayah, text FROM \(sql: table)")).map { row in
                let text: DatabaseValue = row["text"]
                let columns = String.fromDatabaseValue(text)?.searchIndexColumns() ?? (normalized: "", words: "")
                return [row["sura"], row["ayah"], text, columns.normalized.databaseValue, columns.words.databaseValue]
            }
        }

        // Built aside and moved in, so a search never opens a partial index.
        let temporaryURL = folder.appendingPathComponent("\(UUID().uuidString).tmp")
        defer { try? fileManager.removeItem(at: temporaryURL) }

        let database = try DatabaseQueue(path: temporaryURL.path)
        try await database.write { db in
            try db.execute(sql: "CREATE TABLE verses(sura, ayah, text, normalized TEXT NOT NULL, words TEXT NOT NULL)")
            let insert = try db.makeStatement(sql: "INSERT INTO verses VALUES (?, ?, ?, ?, ?)")
            for row in rows {
                try insert.execute(arguments: StatementArguments(row))
            }
        }
        try database.close()

        guard try SearchIndex.url(for: source, in: directory) == url else {
            throw CancellationError() // The source changed while building.
        }
        if !fileManager.fileExists(atPath: url.path) {
            try fileManager.moveItem(at: temporaryURL, to: url)
        }
        // Older indexes, and temporary files of interrupted builds.
        for file in try fileManager.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil) where file.lastPathComponent != url.lastPathComponent {
            try? fileManager.removeItem(at: file)
        }
    }
}
