//
//  AppDependenciesFake.swift
//
//
//  Created by Mohamed Afifi on 2026-10-30.
//

import Analytics
import AnalyticsFake
import AnnotationsService
import AppDependencies
import AuthenticationClient
import AuthenticationClientFake
import BatchDownloader
import CoreDataPersistence
import CoreDataPersistenceTestSupport
import Foundation
import LastPagePersistence
import LegacyDataMigration
import LegacyDataPersistence
import MobileCore
import MobileCoreTestSupport
import NoorUI
import ReadingService

/// The dependencies feature builders read in tests, backed by real temporary stores; the rest are unused.
public final class AppDependenciesFake: AppDependencies {
    // MARK: Lifecycle

    public init(
        appIconCatalog: AppIconCatalog = primaryIconCatalog,
        authenticationClient: any AuthenticationClient = AuthenticationClientFake()
    ) {
        self.appIconCatalog = appIconCatalog
        self.authenticationClient = authenticationClient
    }

    // MARK: Public

    public let authenticationClient: any AuthenticationClient
    public let likelyReadingBookmark = LikelyReadingBookmark()

    public var legacyDataImportCoordinator: LegacyDataImportCoordinator {
        LegacyDataImportCoordinator(
            reader: CoreDataLegacyDataReader(stack: store.stack()),
            quranDataService: quranDataService
        )
    }

    public var quranDataService: MobileSyncDataService { MobileSyncTestDatabase.shared.quranDataService }
    public var lastPagePersistence: LastPagePersistence { fatalError("Unused in tests") }

    public let appIconCatalog: AppIconCatalog

    public var databasesURL: URL { URL(fileURLWithPath: "/tmp") }
    public var wordsDatabase: URL { URL(fileURLWithPath: "/tmp/words.db") }
    public var appHost: URL { URL(string: "https://quran.com")! }
    public var filesAppHost: URL { URL(string: "https://files.quran.com")! }
    public var quranProfileURL: URL { URL(string: "https://quran.com/profile")! }
    public var helpURL: URL { URL(string: "https://help.example.com/help/")! }
    public var logsDirectory: URL { URL(fileURLWithPath: "/tmp/logs") }
    public var isDebugLoggingAlwaysEnabled: Bool { false }
    public var databasesDirectory: URL { URL(fileURLWithPath: "/tmp") }
    public var supportsCloudKit: Bool { false }
    public var downloadManager: DownloadManager { fatalError("Unused in tests") }
    public var analytics: AnalyticsLibrary { AnalyticsLibrarySpy() }
    public var readingResources: ReadingResourcesService { fatalError("Unused in tests") }
    public var remoteResources: ReadingRemoteResources? { nil }
    public var coreDataStack: CoreDataStack { fatalError("Unused in tests") }

    // MARK: Internal

    /// A catalog with only the primary icon.
    @usableFromInline static var primaryIconCatalog: AppIconCatalog {
        AppIconCatalog(sections: [
            .init(id: "all", title: "All", previewSize: .large, options: [
                AppIconOption(
                    id: "primary",
                    alternateIconName: nil,
                    name: "Primary",
                    previewImageName: "app-icon-primary",
                    artworkImageName: "app-artwork-primary",
                    accent: AppIconAccent(light: .black, dark: .white, onDark: .black)
                ),
            ]),
        ])
    }

    // MARK: Private

    /// Backs the legacy import.
    private let store = TemporaryCoreDataStore()
}
