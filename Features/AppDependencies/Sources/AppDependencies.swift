//
//  AppDependencies.swift
//
//
//  Created by Mohamed Afifi on 2023-06-18.
//

import Analytics
import AnnotationsService
import AuthenticationClient
import BatchDownloader
import CoreDataPersistence
import Foundation
import LastPagePersistence
#if QURAN_SYNC
import LegacyDataMigration
import MobileSync
#endif
import NoorUI
import NotePersistence
import PageBookmarkPersistence
import QuranResources
import QuranTextKit
import ReadingService
import SystemDependencies

public protocol AppDependencies {
    var databasesURL: URL { get }
    var quranUthmaniV2Database: URL { get }
    var wordsDatabase: URL { get }
    var appHost: URL { get }
    var filesAppHost: URL { get }
    var quranProfileURL: URL { get }
    var logsDirectory: URL { get }
    var isDebugLoggingAlwaysEnabled: Bool { get }
    var databasesDirectory: URL { get }

    var supportsCloudKit: Bool { get }

    var downloadManager: DownloadManager { get }
    var analytics: AnalyticsLibrary { get }
    var readingResources: ReadingResourcesService { get }
    var remoteResources: ReadingRemoteResources? { get }

    /// The Core Data store behind the persistence services. Launch opens it before
    /// building the app, so a device that's out of storage can recover instead of crashing.
    var coreDataStack: CoreDataStack { get }
    var lastPagePersistence: LastPagePersistence { get }
    var notePersistence: NotePersistence { get }
    var pageBookmarkPersistence: PageBookmarkPersistence { get }

    /// The Home Screen icons the app offers.
    var appIconCatalog: AppIconCatalog { get }

    #if QURAN_SYNC
    var authenticationClient: any AuthenticationClient { get }
    var quranDataService: MobileSyncDataService { get }
    /// Imports the legacy Core Data store. Share one instance so scans never overlap.
    var legacyDataImportCoordinator: LegacyDataImportCoordinator { get }
    /// The reading bookmark the reader offers first. Share one instance so it outlives each reader.
    var likelyReadingBookmark: LikelyReadingBookmark { get }
    #endif
}

extension AppDependencies {
    public var quranUthmaniV2Database: URL { QuranResources.quranUthmaniV2Database }

    @MainActor
    public func lastPageService() -> any LastPageService {
        #if QURAN_SYNC
        return MobileSyncLastPageService(quranDataService: quranDataService)
        #else
        return PersistenceLastPageService(persistence: lastPagePersistence)
        #endif
    }

    public func textDataService() -> QuranTextDataService {
        QuranTextDataService(
            databasesURL: databasesURL,
            quranFileURL: quranUthmaniV2Database
        )
    }

    public func noteService() -> NoteService {
        NoteService(
            persistence: notePersistence,
            analytics: analytics
        )
    }

    @MainActor
    public func appIconService() -> AppIconService {
        AppIconService(
            catalog: appIconCatalog,
            iconAccess: DefaultAlternateIconAccess(),
            bundle: DefaultSystemBundle()
        )
    }

    #if QURAN_SYNC
    public func readingBookmarkService() -> MobileSyncReadingBookmarkService {
        MobileSyncReadingBookmarkService(quranDataService: quranDataService)
    }

    public func mobileSyncNoteService() -> MobileSyncNoteService {
        MobileSyncNoteService(quranDataService: quranDataService)
    }

    public func ayahBookmarkCollectionService() -> AyahBookmarkCollectionService {
        AyahBookmarkCollectionService(quranDataService: quranDataService)
    }

    public func ayahHighlightService() -> MobileSyncAyahHighlightService {
        MobileSyncAyahHighlightService(quranDataService: quranDataService)
    }
    #endif
}
