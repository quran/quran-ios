// swift-tools-version:5.8

import Foundation
import PackageDescription

// Disable before commit, see https://forums.swift.org/t/concurrency-checking-in-swift-packages-unsafeflags/61135
let enforceSwiftConcurrencyChecks = false

let swiftConcurrencySettings: [SwiftSetting] = [
    .unsafeFlags([
        "-Xfrontend", "-strict-concurrency=complete",
    ]),
]

let quranSyncValue = ProcessInfo.processInfo.environment["QURAN_SYNC"]?
    .trimmingCharacters(in: .whitespacesAndNewlines)
let quranSyncEnabled = quranSyncValue != nil && quranSyncValue != "0" && quranSyncValue != ""
let quranSyncSettings: [SwiftSetting] = quranSyncEnabled ? [
    .define("QURAN_SYNC"),
] : []
let localMobileSyncPackagePath = ProcessInfo.processInfo.environment["MOBILE_SYNC_SPM_PATH"]?
    .trimmingCharacters(in: .whitespacesAndNewlines)
let mobileSyncPackageDependency: Package.Dependency = {
    if let localMobileSyncPackagePath, !localMobileSyncPackagePath.isEmpty {
        return .package(path: localMobileSyncPackagePath)
    }
    return .package(url: "https://github.com/quran/mobile-sync-spm.git", .upToNextMinor(from: "0.5.1"))
}()

let mobileSyncPackageDependencies: [Package.Dependency] =
    quranSyncEnabled ? [mobileSyncPackageDependency] : []
let mobileSyncTargetDependencies: [Target.Dependency] = quranSyncEnabled ? [
    .product(name: "MobileSync", package: "mobile-sync-spm"),
] : []
let mobileSyncTestSupportDependencies: [Target.Dependency] = quranSyncEnabled ? [
    .product(name: "MobileSyncTestSupport", package: "mobile-sync-spm"),
] : []

let settings = (enforceSwiftConcurrencyChecks ? swiftConcurrencySettings : []) + quranSyncSettings

let targets = [
    coreTargets(),
    modelTargets(),
    uiTargets(),
    dataTargets(),
    domainTargets(),
    featuresTargets(),
]
.flatMap { $0 }
.flatMap { $0 }

let package = Package(
    name: "QuranEngine",
    defaultLocalization: "en",
    platforms: [
        .iOS(.v15),
    ],
    products: libraries(from: targets),
    dependencies: [
        // Logging
        .package(url: "https://github.com/apple/swift-log", from: "1.4.2"),

        // Helpers
        .package(url: "https://github.com/apple/swift-collections", from: "1.0.3"),

        // Zip
        .package(url: "https://github.com/weichsel/ZIPFoundation", from: "0.9.20"),

        // Database
        .package(url: "https://github.com/groue/GRDB.swift", from: "6.29.1"),

        // Async
        .package(url: "https://github.com/apple/swift-async-algorithms", from: "0.1.0"),

        // UI
        .package(url: "https://github.com/GenericDataSource/GenericDataSource", from: "3.1.3"),
        .package(url: "https://github.com/mohamede1945/Popover", branch: "master"),

        // Testing
        .package(url: "https://github.com/pointfreeco/swift-snapshot-testing", from: "1.9.0"),
        .package(url: "https://github.com/pointfreeco/combine-schedulers", from: "1.0.0"),

    ] + mobileSyncPackageDependencies, targets: validated(targets) + [testTargetLinkingAllPackageTargets(targets)]
)

private func coreTargets() -> [[Target]] {
    let type = TargetType.core
    return [
        target(type, name: "SystemDependencies", dependencies: [
            "Utilities",
            "ZIPFoundation",
            .product(name: "AsyncAlgorithms", package: "swift-async-algorithms"),
        ], testDependencies: [
            "ZIPFoundation",
        ]),
        target(type, name: "SystemDependenciesFake", hasTests: false, dependencies: [
            "SystemDependencies",
            "Utilities",
        ]),

        target(type, name: "Locking", hasTests: false, dependencies: []),
        target(type, name: "Preferences", dependencies: []),

        target(type, name: "VLogging", hasTests: false, dependencies: [
            .product(name: "Logging", package: "swift-log"),
        ]),

        target(type, name: "Analytics", dependencies: [
            "VLogging",
        ]),
        target(type, name: "AnalyticsFake", hasTests: false, dependencies: [
            "Analytics",
            "Utilities",
        ]),

        target(type, name: "Caching", dependencies: [
            "Locking",
            "Utilities",
        ], testDependencies: [
            "AsyncUtilitiesForTesting",
        ]),

        target(type, name: "Timing", hasTests: false, dependencies: [
            "Locking",
        ]),

        target(type, name: "WeakSet", hasTests: false, dependencies: [
            "Locking",
        ]),

        target(type, name: "Crashing", dependencies: [
            "Locking",
        ]),

        target(type, name: "Utilities", dependencies: [
            "VLogging",
        ], testDependencies: [
            "AsyncUtilitiesForTesting",
        ]),

        target(type, name: "AppMigrator", dependencies: [
            "Preferences",
            "VLogging",
            "SystemDependencies",
        ], testDependencies: [
            "SystemDependenciesFake",
        ]),

        target(type, name: "Localization", dependencies: []),

        target(type, name: "AsyncUtilitiesForTesting", hasTests: false, dependencies: [
            .product(name: "AsyncAlgorithms", package: "swift-async-algorithms"),
        ]),
    ]
}

private func modelTargets() -> [[Target]] {
    let type = TargetType.model
    return [
        target(type, name: "QuranKit"),
        target(type, name: "QuranLocalization", dependencies: [
            "Localization",
            "QuranKit",
        ], testDependencies: [
            "QuranKit",
        ]),
        target(type, name: "QuranGeometry", dependencies: [
            "QuranKit",
        ]),
        target(type, name: "QuranAudio", hasTests: false, dependencies: [
            "Utilities",
            "QuranKit",
        ]),
        target(type, name: "QuranText", hasTests: false, dependencies: [
            "Utilities",
            "QuranKit",
        ]),
        target(type, name: "QuranAnnotations", dependencies: [
            "QuranKit",
        ]),
    ]
}

private func uiTargets() -> [[Target]] {
    let type = TargetType.ui
    return [
        target(type, name: "ViewConstrainer", hasTests: false),
        target(type, name: "UIx", dependencies: [
            "Crashing",
            "ViewConstrainer",
            "VLogging",
        ]),
        target(type, name: "NoorFont", hasTests: false, resources: [
            .process("Resources"),
        ]),
        target(type, name: "NoorUI", dependencies: [
            "QuranAudio",
            "UIx",
            "Crashing",
            "Localization",
            "Preferences",
            "QuranKit",
            "QuranLocalization",
            "QuranText",
            "QuranAnnotations",
            "QuranGeometry",
            "NoorFont",
            "SystemDependencies",
            "Utilities",
            "VLogging",
            .product(name: "GenericDataSources", package: "GenericDataSource"),
        ], resources: [
            .process("Colors/Colors.xcassets"),
            .process("Images/Images.xcassets"),
        ], testDependencies: [
            "Localization",
            "QuranAudio",
            "QuranKit",
            "QuranLocalization",
            "SystemDependenciesFake",
            "UIx",
        ]),
    ]
}

private func dataTargets() -> [[Target]] {
    let type = TargetType.data
    return [
        target(type, name: "SyncLogging", dependencies: [
            .product(name: "Logging", package: "swift-log"),
        ] + mobileSyncTargetDependencies, testDependencies: [
            .product(name: "Logging", package: "swift-log"),
        ] + mobileSyncTargetDependencies),

        // MARK: - Page Bookmarks

        target(type, name: "PageBookmarkPersistence", dependencies: [
            "CoreDataModel",
            "CoreDataPersistence",
            "QuranKit",
        ], testDependencies: [
            "AsyncUtilitiesForTesting",
            "CoreDataPersistenceTestSupport",
        ]),

        target(type, name: "SyncedPageBookmarkPersistence", dependencies: [
            "SQLitePersistence",
            .product(name: "GRDB", package: "GRDB.swift"),
        ], testDependencies: [
            "AsyncUtilitiesForTesting",
        ]),

        // MARK: - Core Data

        target(type, name: "LastPagePersistence", dependencies: [
            "CoreDataModel",
            "CoreDataPersistence",
            "QuranKit",
        ], testDependencies: [
            "AsyncUtilitiesForTesting",
            "CoreDataPersistenceTestSupport",
        ]),

        target(type, name: "LegacyDataPersistence", dependencies: [
            "CoreDataModel",
            "CoreDataPersistence",
            "QuranAnnotations",
            "QuranKit",
        ] + mobileSyncTargetDependencies, testDependencies: [
            "CoreDataModel",
            "CoreDataPersistenceTestSupport",
            "QuranAnnotations",
        ] + mobileSyncTargetDependencies),

        target(type, name: "NotePersistence", dependencies: [
            "CoreDataModel",
            "CoreDataPersistence",
            "SystemDependencies",
        ], testDependencies: [
            "AsyncUtilitiesForTesting",
            "CoreDataPersistenceTestSupport",
        ]),

        target(type, name: "CoreDataPersistence", dependencies: [
            "Utilities",
            "VLogging",
            "Crashing",
            "SystemDependencies",
        ], testDependencies: [
            "AsyncUtilitiesForTesting",
            "CoreDataModel",
            "CoreDataPersistenceTestSupport",
        ]),

        target(type, name: "CoreDataPersistenceTestSupport", hasTests: false, dependencies: [
            "CoreDataPersistence",
            "CoreDataModel",
            "SystemDependenciesFake",
            "Utilities",
        ]),

        target(type, name: "CoreDataModel", hasTests: false, dependencies: [
            "CoreDataPersistence",
        ]),

        // MARK: - SQLite

        target(type, name: "SQLitePersistence", dependencies: [
            "Utilities",
            "VLogging",
            "Localization",
            .product(name: "GRDB", package: "GRDB.swift"),
        ], testDependencies: [
            "AsyncUtilitiesForTesting",
        ]),

        target(type, name: "AudioTimingPersistence", hasTests: false, dependencies: [
            "SQLitePersistence",
            "QuranAudio",
        ]),

        target(type, name: "WordFramePersistence", hasTests: false, dependencies: [
            "SQLitePersistence",
            "QuranGeometry",
        ]),

        target(type, name: "LinePagePersistence", dependencies: [
            "SQLitePersistence",
            "QuranGeometry",
            "QuranKit",
        ], testDependencies: ["TestResources"]),

        target(type, name: "WordTextPersistence", hasTests: false, dependencies: [
            "SQLitePersistence",
            "QuranKit",
        ]),

        target(type, name: "VerseTextPersistence", dependencies: [
            "Crashing",
            "SQLitePersistence",
            "QuranKit",
            "QuranText",
        ], testDependencies: [
            .product(name: "GRDB", package: "GRDB.swift"),
            "QuranKit",
        ]),

        target(type, name: "TranslationPersistence", hasTests: false, dependencies: [
            "SQLitePersistence",
            "QuranText",
        ]),

        // MARK: - Networking

        target(type, name: "NetworkSupport", dependencies: [
            "Crashing",
            "Localization",
            "Utilities",
        ], testDependencies: [
            "AsyncUtilitiesForTesting",
            "NetworkSupportFake",
        ]),

        target(type, name: "NetworkSupportFake", hasTests: false, dependencies: [
            "NetworkSupport",
            "AsyncUtilitiesForTesting",
            .product(name: "AsyncAlgorithms", package: "swift-async-algorithms"),
        ]),

        target(type, name: "BatchDownloader", dependencies: [
            "SQLitePersistence",
            "Crashing",
            "WeakSet",
            "NetworkSupport",
            "SystemDependencies",
        ], testDependencies: [
            "BatchDownloaderFake",
            .product(name: "AsyncAlgorithms", package: "swift-async-algorithms"),
        ]),

        target(type, name: "BatchDownloaderFake", hasTests: false, dependencies: [
            "BatchDownloader",
            "NetworkSupportFake",
            "SQLitePersistence",
        ]),

        // MARK: - Quran.com OAuth

        target(type, name: "AuthenticationClient", dependencies: [
            "Localization",
            "Utilities",
            "VLogging",
        ] + mobileSyncTargetDependencies, testDependencies: [
            "AuthenticationClientFake",
        ] + mobileSyncTargetDependencies + mobileSyncTestSupportDependencies),

        target(type, name: "AuthenticationClientFake", hasTests: false, dependencies: [
            "AuthenticationClient",
            "Utilities",
        ] + mobileSyncTargetDependencies),
    ]
}

private func domainTargets() -> [[Target]] {
    let type = TargetType.domain
    return [
        target(type, name: "QueuePlayer", dependencies: [
            "QuranAudio",
            "Timing",
        ], testDependencies: [
            "QuranAudio",
        ]),

        target(type, name: "QuranResources", hasTests: false, resources: [
            .copy("Databases"),
        ]),

        target(type, name: "TestResources", hasTests: false, resources: [
            .copy("test_data"),
        ]),

        target(type, name: "ReciterService", dependencies: [
            "Localization",
            "SystemDependencies",
            "Utilities",
            "QuranKit",
            "Preferences",
            "QuranAudio",
            "VLogging",
            "Crashing",
            .product(name: "OrderedCollections", package: "swift-collections"),
        ], testDependencies: [
            "ReciterServiceFake",
            "SystemDependenciesFake",
        ]),

        target(type, name: "ReciterServiceFake", hasTests: false, dependencies: [
            "ReciterService",
            "SystemDependenciesFake",
            "TestResources",
        ]),

        target(type, name: "AudioUpdater", dependencies: [
            "NetworkSupport",
            "Preferences",
            "AudioTimingPersistence",
            "SystemDependencies",
            "VLogging",
            "Crashing",
            "ReciterService",
        ], testDependencies: [
            "NetworkSupportFake",
            "ReciterServiceFake",
            "SystemDependenciesFake",
        ]),

        target(type, name: "AudioTimingService", hasTests: false, dependencies: [
            "AudioTimingPersistence",
        ]),

        target(type, name: "QuranAudioKit", dependencies: [
            "QuranAudio",
            "BatchDownloader",
            "AudioTimingService",
            "ReciterService",
            "QuranLocalization",
            "QuranTextKit",
            "QueuePlayer",
            "SystemDependencies",
        ], testDependencies: [
            "SystemDependenciesFake",
            "TranslationServiceFake",
            "BatchDownloaderFake",
            "ReciterServiceFake",
            .product(name: "SnapshotTesting", package: "swift-snapshot-testing"),
        ], testExclude: [
            "__Snapshots__",
        ]),

        target(type, name: "QuranTextKit", dependencies: [
            "TranslationService",
            "WordFrameService",
            "QuranKit",
            "QuranLocalization",
            "QuranText",
            "VerseTextPersistence",
        ], testDependencies: [
            .product(name: "SnapshotTesting", package: "swift-snapshot-testing"),
            "ReadingService",
            "QuranLocalization",
            "TranslationServiceFake",
            "SystemDependenciesFake",
            "TestResources",
            "QuranResources",
        ], testExclude: [
            "__Snapshots__",
        ]),

        target(type, name: "TranslationService", dependencies: [
            "QuranText",
            "TranslationPersistence",
            "VerseTextPersistence",
            "BatchDownloader",
            "Localization",
            "Preferences",
            "SystemDependencies",
        ], testDependencies: [
            "TranslationServiceFake",
            "BatchDownloaderFake",
            "VerseTextPersistence",
        ]),

        target(type, name: "TranslationServiceFake", hasTests: false, dependencies: [
            "TranslationService",
            "NetworkSupportFake",
            "SystemDependenciesFake",
            "Utilities",
            "TestResources",
            "AsyncUtilitiesForTesting",
        ]),

        target(type, name: "WordFrameService", hasTests: false, dependencies: [
            "WordFramePersistence",
        ]),

        target(type, name: "WordTextService", dependencies: [
            "QuranText",
            "WordTextPersistence",
            "Preferences",
            "Crashing",
        ], testDependencies: [
            "TestResources",
        ]),

        target(type, name: "ImageService", dependencies: [
            "QuranGeometry",
            "WordFrameService",
            "SystemDependencies",
        ], testDependencies: [
            "ReadingService",
            .product(name: "SnapshotTesting", package: "swift-snapshot-testing"),
            "TestResources",
        ], testExclude: [
            "__Snapshots__",
        ]),

        target(type, name: "ReadingService", dependencies: [
            "QuranKit",
            "VLogging",
            "Preferences",
            "BatchDownloader",
            "SystemDependencies",
            "Utilities",
            .product(name: "CombineSchedulers", package: "combine-schedulers"),
        ], testDependencies: [
            "AsyncUtilitiesForTesting",
            "SystemDependenciesFake",
            "BatchDownloaderFake",
        ]),

        target(type, name: "AnnotationsService", dependencies: [
            "QuranAnnotations",
            "QuranKit",
            "LastPagePersistence",
            "NotePersistence",
            "PageBookmarkPersistence",
            "Preferences",
            "QuranTextKit",
            "Localization",
            "Analytics",
            "Utilities",
        ] + mobileSyncTargetDependencies, testDependencies: [
            "AnalyticsFake",
            "LastPagePersistence",
            "PageBookmarkPersistence",
            "QuranKit",
        ] + mobileSyncTestSupportDependencies),

        target(type, name: "LegacyDataMigration", dependencies: [
            "Crashing",
            "LegacyDataPersistence",
            "Preferences",
            "VLogging",
        ] + mobileSyncTargetDependencies, testDependencies: [
            "AsyncUtilitiesForTesting",
            "CoreDataModel",
            "CoreDataPersistence",
            "CoreDataPersistenceTestSupport",
            "LegacyDataPersistence",
            .product(name: "AsyncAlgorithms", package: "swift-async-algorithms"),
        ] + mobileSyncTargetDependencies + mobileSyncTestSupportDependencies),

        target(type, name: "SettingsService", hasTests: false, dependencies: [
            "Analytics",
            "Preferences",
            "Utilities",

        ]),
    ]
}

private func featuresTargets() -> [[Target]] {
    let type = TargetType.features
    return [
        target(type, name: "AppDependencies", hasTests: false, dependencies: [
            "CoreDataPersistence",
            "NotePersistence",
            "QuranTextKit",
            "Analytics",
            "AnnotationsService",
            "BatchDownloader",
            "LastPagePersistence",
            "NoorUI",
            "ReadingService",
            "QuranResources",
            "AuthenticationClient",
            "LegacyDataMigration",
            "SystemDependencies",
        ] + mobileSyncTargetDependencies),

        target(type, name: "AppDependenciesFake", hasTests: false, dependencies: [
            "Analytics",
            "AnalyticsFake",
            "AnnotationsService",
            "AppDependencies",
            "AuthenticationClient",
            "AuthenticationClientFake",
            "BatchDownloader",
            "CoreDataPersistence",
            "CoreDataPersistenceTestSupport",
            "LastPagePersistence",
            "LegacyDataMigration",
            "LegacyDataPersistence",
            "NoorUI",
            "NotePersistence",
            "PageBookmarkPersistence",
            "ReadingService",
        ] + mobileSyncTargetDependencies + mobileSyncTestSupportDependencies),

        target(type, name: "FeaturesSupport", dependencies: [
            "BatchDownloader",
            "Analytics",
            "AnnotationsService",
            "AuthenticationClient",
            "Crashing",
            "Localization",
            "NoorUI",
            "Preferences",
            "QuranAnnotations",
            "QuranKit",
            "SystemDependencies",
            "VLogging",
        ], testDependencies: [
            "AnalyticsFake",
            "AuthenticationClientFake",
            "Localization",
            "NoorUI",
            "SystemDependenciesFake",
        ]),

        target(type, name: "ReciterListFeature", hasTests: false, dependencies: [
            "QuranAudio",
            "NoorUI",
            "ReciterService",
        ]),

        target(type, name: "AyahMenuFeature", dependencies: [
            "Analytics",
            "AppDependencies",
            "QuranAudioKit",
            "AnnotationsService",
            "FeaturesSupport",
            "NoorUI",
            "Preferences",
            "QuranLocalization",
            "Utilities",
        ], testDependencies: [
            "AnalyticsFake",
            "NotePersistence",
            "QuranResources",
        ] + mobileSyncTargetDependencies + mobileSyncTestSupportDependencies),

        target(type, name: "ReadingBookmarkMenuFeature", dependencies: [
            "AnnotationsService",
            "AppDependencies",
            "FeaturesSupport",
            "Localization",
            "NoorUI",
            "Preferences",
            "QuranAnnotations",
            "QuranKit",
            "UIx",
        ], testDependencies: [
            "AppDependenciesFake",
        ] + mobileSyncTestSupportDependencies),

        target(type, name: "WhatsNewFeature", dependencies: [
            "NoorUI",
            "Analytics",
            "AppMigrator",
            "AuthenticationClient",
            "FeaturesSupport",
            "Localization",
            "UIx",
            "VLogging",
        ], resources: [
            .copy("whats-new.plist"),
        ], testDependencies: [
            "Analytics",
            "AnalyticsFake",
            "AppMigrator",
            "AuthenticationClientFake",
        ] + mobileSyncTargetDependencies),

        target(type, name: "WordPointerFeature", dependencies: [
            "AppDependencies",
            "WordTextService",
            "NoorUI",
            .product(name: "Popover_OC", package: "Popover"),
        ], testDependencies: [
            "QuranKit",
            "TestResources",
        ]),

        target(type, name: "AppMigrationFeature", dependencies: [
            "LegacyDataMigration",
            "SystemDependencies",
            "VLogging",
            "AppMigrator",
            "ReciterService",
            "Utilities",
            "NoorUI",
        ], testDependencies: [
            "AppMigrator",
            "CoreDataPersistence",
            "CoreDataPersistenceTestSupport",
            "LegacyDataMigration",
            "LegacyDataPersistence",
        ] + mobileSyncTargetDependencies + mobileSyncTestSupportDependencies),

        target(type, name: "AdvancedAudioOptionsFeature", dependencies: [
            "QuranAudio",
            "NoorUI",
            "ReciterListFeature",
            "QuranAudioKit",
            "QuranLocalization",
        ]),

        target(type, name: "AudioBannerFeature", dependencies: [
            "QuranAudio",
            "Caching",
            "AppDependencies",
            "NoorUI",
            "UIx",
            "ReciterListFeature",
            "AdvancedAudioOptionsFeature",
        ], testDependencies: [
            "AdvancedAudioOptionsFeature",
            "AnalyticsFake",
            "BatchDownloaderFake",
            "NoorUI",
            "QuranAudioKit",
            "QuranKit",
            "ReciterListFeature",
            "ReciterService",
            "SystemDependenciesFake",
        ]),

        target(type, name: "AudioDownloadsFeature", dependencies: [
            "AppDependencies",
            "QuranAudioKit",
            "NoorUI",
            "ReadingService",
        ], testDependencies: [
            "QuranAudio",
        ]),

        target(type, name: "MoreMenuFeature", dependencies: [
            "NoorUI",
            "QuranTextKit",
            "WordTextService",
        ]),

        target(type, name: "NoteEditorFeature", dependencies: [
            "Analytics",
            "AppDependencies",
            "AnnotationsService",
            "FeaturesSupport",
            "NoorUI",
            "QuranTextKit",
        ], testDependencies: [
            "Analytics",
            "AnalyticsFake",
            "AnnotationsService",
            "AuthenticationClientFake",
            "NoorUI",
            "QuranAnnotations",
            "QuranKit",
            "QuranResources",
            "SystemDependenciesFake",
        ] + mobileSyncTestSupportDependencies),

        target(type, name: "BookmarksFeature", dependencies: [
            "Analytics",
            "AppDependencies",
            "AuthenticationClient",
            "FeaturesSupport",
            "AnnotationsService",
            "LegacyDataMigration",
            "NoorUI",
            "Preferences",
            "QuranTextKit",
            "QuranLocalization",
            "ReadingService",
            "Utilities",
        ] + mobileSyncTargetDependencies, testDependencies: [
            "Analytics",
            "AnalyticsFake",
            "AnnotationsService",
            "AuthenticationClient",
            "AuthenticationClientFake",
            "LegacyDataMigration",
            "PageBookmarkPersistence",
            "QuranResources",
            "SystemDependenciesFake",
        ] + mobileSyncTargetDependencies + mobileSyncTestSupportDependencies),

        target(type, name: "QuranPagesFeature", dependencies: [
            "NoorUI",
            "QuranKit",
            "Caching",
        ], testDependencies: [
            "QuranKit",
        ]),

        target(type, name: "QuranImageFeature", dependencies: [
            "AppDependencies",
            "QuranGeometry",
            "NoorUI",
            "ImageService",
            "LinePagePersistence",
            "ReadingService",
            "QuranPagesFeature",
            "QuranLocalization",
            "QuranTextKit",
            "Caching",
        ], testDependencies: ["TestResources", "UIx"]),

        target(type, name: "ReadingSelectorFeature", dependencies: [
            "AppDependencies",
            "ReadingService",
            "ImageService",
            "NoorUI",
            "QuranGeometry",
            "QuranKit",
        ], testDependencies: [
            "BatchDownloaderFake",
            "QuranKit",
            "SystemDependenciesFake",
        ]),

        target(type, name: "QuranTranslationFeature", dependencies: [
            "AppDependencies",
            "NoorUI",
            "QuranAnnotations",
            "ReadingService",
            "QuranPagesFeature",
            "QuranLocalization",
            "QuranTextKit",
        ], testDependencies: [
            "QuranKit",
            "QuranText",
            "UIx",
        ]),

        target(type, name: "QuranContentFeature", dependencies: [
            "QuranImageFeature",
            "QuranTranslationFeature",
            "Utilities",
            .product(name: "CombineSchedulers", package: "combine-schedulers"),
        ], testDependencies: [
            "AnalyticsFake",
            "AnnotationsService",
            "AppDependenciesFake",
            "QuranAnnotations",
            "QuranKit",
            .product(name: "CombineSchedulers", package: "combine-schedulers"),
        ] + mobileSyncTestSupportDependencies),

        target(type, name: "TranslationsFeature", dependencies: [
            "AppDependencies",
            "TranslationService",
            "NoorUI",
        ], testDependencies: [
            "AnalyticsFake",
            "BatchDownloaderFake",
            "NetworkSupportFake",
            "TestResources",
            "TranslationPersistence",
            "TranslationServiceFake",
        ]),

        target(type, name: "NotesFeature", dependencies: [
            "AnnotationsService",
            "AuthenticationClient",
            "QuranTextKit",
            "AppDependencies",
            "FeaturesSupport",
            "LegacyDataMigration",
            "Preferences",
            "ReadingService",
            "NoorUI",
            "QuranLocalization",
            "NoteEditorFeature",
        ] + mobileSyncTargetDependencies, testDependencies: [
            "AuthenticationClientFake",
            "LegacyDataMigration",
            "QuranResources",
        ] + mobileSyncTargetDependencies + mobileSyncTestSupportDependencies),

        target(type, name: "TranslationVerseFeature", hasTests: false, dependencies: [
            "AppDependencies",
            "Localization",
            "NoorUI",
            "ReadingService",
            "MoreMenuFeature",
            "TranslationsFeature",
            "QuranTranslationFeature",
            "QuranLocalization",
            "QuranTextKit",
            "Caching",
        ]),

        target(type, name: "SearchFeature", dependencies: [
            "AppDependencies",
            "QuranTextKit",
            "QuranLocalization",
            "FeaturesSupport",
            "ReadingService",
            "NoorUI",
        ], testDependencies: [
            "AnalyticsFake",
            "QuranResources",
            "QuranText",
        ]),

        target(type, name: "HomeFeature", hasTests: false, dependencies: [
            "AppDependencies",
            "ReadingSelectorFeature",
            "ReadingService",
            "AnnotationsService",
            "FeaturesSupport",
            "NoorUI",
            "Preferences",
            "QuranLocalization",
        ]),

        target(type, name: "QuranViewFeature", dependencies: [
            "Crashing",
            "UIx",
            "AudioBannerFeature",
            "QuranContentFeature",
            "AyahMenuFeature",
            "MoreMenuFeature",
            "NoteEditorFeature",
            "NotesFeature",
            "WordPointerFeature",
            "WordTextService",
            "TranslationsFeature",
            "TranslationVerseFeature",
            "FeaturesSupport",
            "BookmarksFeature",
            "NoorUI",
            "ReadingService",
            "QuranLocalization",
            "ReadingBookmarkMenuFeature",
        ], testDependencies: [
            "AnalyticsFake",
            "AppDependenciesFake",
        ] + mobileSyncTargetDependencies + mobileSyncTestSupportDependencies),

        target(type, name: "AppIconFeature", dependencies: [
            "Analytics",
            "AppDependencies",
            "Localization",
            "NoorUI",
            "UIx",
            "VLogging",
        ], testDependencies: [
            "Analytics",
            "AnalyticsFake",
            "NoorUI",
            "SystemDependenciesFake",
        ]),

        target(type, name: "SettingsFeature", dependencies: [
            "AppDependencies",
            "AppIconFeature",
            "AuthenticationClient",
            "FeaturesSupport",
            "LegacyDataMigration",
            "SettingsService",
            "NoorUI",
            "NoteEditorFeature",
            "AnnotationsService",
            "ReadingService",
            "QuranAnnotations",
            "QuranKit",
            "QueuePlayer",
            "QuranAudio",
            "QuranAudioKit",
            "QuranTextKit",
            "ReciterListFeature",
            "ReciterService",
            "VLogging",
            "AudioDownloadsFeature",
            "TranslationsFeature",
            "ReadingSelectorFeature",
            "Preferences",
            "SystemDependencies",
            "ZIPFoundation",
        ] + mobileSyncTargetDependencies, testDependencies: [
            "Analytics",
            "AnalyticsFake",
            "AppDependencies",
            "AppDependenciesFake",
            "AppIconFeature",
            "AudioDownloadsFeature",
            "AuthenticationClient",
            "AuthenticationClientFake",
            "CoreDataPersistence",
            "CoreDataPersistenceTestSupport",
            "LegacyDataMigration",
            "LegacyDataPersistence",
            "NoorUI",
            "QueuePlayer",
            "QuranAudio",
            "QuranAudioKit",
            "QuranTextKit",
            "ReadingSelectorFeature",
            "ReciterListFeature",
            "ReciterService",
            "ReciterServiceFake",
            "SettingsService",
            "SystemDependenciesFake",
            "TranslationsFeature",
            "ZIPFoundation",
        ] + mobileSyncTargetDependencies + mobileSyncTestSupportDependencies),

        target(type, name: "AppStructureFeature", dependencies: [
            "Analytics",
            "AppIconFeature",
            "AppMigrator",
            "AuthenticationClient",
            "CoreDataPersistence",
            "Crashing",
            "FeaturesSupport",
            "NoorUI",
            "Preferences",
            "QueuePlayer",
            "QuranAudio",
            "QuranAudioKit",
            "QuranKit",
            "QuranText",
            "QuranTextKit",
            "ReadingService",
            "ReciterService",
            "SystemDependencies",
            "TranslationService",
            "WordTextService",
            "HomeFeature",
            "BookmarksFeature",
            "NotesFeature",
            "SearchFeature",
            "SettingsFeature",
            "QuranViewFeature",
            "WhatsNewFeature",
            "AudioUpdater",
            "AppMigrationFeature",
            "SyncLogging",
            "Utilities",
        ] + mobileSyncTargetDependencies, testDependencies: [
            "AnalyticsFake",
            "AuthenticationClientFake",
            "CoreDataModel",
            "ReciterServiceFake",
            "SystemDependenciesFake",
        ] + mobileSyncTestSupportDependencies),
    ]
}

// MARK: - Builders

enum TargetType: String {
    case core = "Core"
    case data = "Data"
    case domain = "Domain"
    case model = "Model"
    case ui = "UI"
    case features = "Features"

    // MARK: Internal

    // swiftformat:disable consecutiveSpaces
    static let validDependencies: [TargetType: Set<TargetType>] = [
        .core:     [.core],
        .model:    [.core, .model],
        .ui:       [.core, .model, .ui],
        .data:     [.core, .model, .data],
        .domain:   [.core, .model, .data, .domain],
        .features: [.core, .model, .data, .domain, .ui, .features],
    ]
    // swiftformat:enable consecutiveSpaces
}

func target(
    _ type: TargetType,
    name: String,
    hasTests: Bool = true,
    otherSettings: [SwiftSetting] = [],
    dependencies: [Target.Dependency] = [],
    resources: [Resource]? = nil,
    testDependencies: [Target.Dependency] = [],
    testExclude: [String] = [],
    testResources: [Resource]? = nil
) -> [Target] {
    var targets: [Target] = [
        .target(
            name: name,
            dependencies: dependencies,
            path: type.rawValue + "/" + name + "/Sources",
            resources: resources,
            swiftSettings: settings + otherSettings
        ),
    ]
    guard hasTests else {
        return targets
    }
    targets.append(
        .testTarget(
            name: name + "Tests",
            dependencies: [.init(stringLiteral: name)] + testDependencies,
            path: type.rawValue + "/" + name + "/Tests",
            exclude: testExclude,
            resources: testResources,
            swiftSettings: settings
        )
    )
    return targets
}

func library(_ name: String) -> PackageDescription.Product {
    .library(name: name, targets: [name])
}

func validated(_ targets: [Target]) -> [Target] {
    validateDependenciesStructure(targets)
    validateNoTestDependenciesInAppTargets(targets)
    return targets
}

func validateNoTestDependenciesInAppTargets(_ targets: [Target]) {
    func isTestRelatedTargetName(_ name: String) -> Bool {
        ["fake", "test"].contains { testName in name.lowercased().contains(testName) }
    }

    let targets = targets.filter { target in !target.isTest && !isTestRelatedTargetName(target.name) }
    for target in targets {
        for dependency in target.dependencies {
            let dependencyName = dependencyName(of: dependency)
            if isTestRelatedTargetName(dependencyName) {
                fatalError("""

                Incorrect dependency.
                Target \(target.name) shouldn't depend on \(dependencyName) as it's a test dependency.

                """)
            }
        }
    }
}

func validateDependenciesStructure(_ targets: [Target]) {
    var targetTypes: [String: TargetType] = [:]
    for target in targets {
        let parentDirectory = target.path!.components(separatedBy: "/")[0]
        targetTypes[target.name] = TargetType(rawValue: parentDirectory)!
    }

    for target in targets {
        let targetType = targetTypes[target.name]!
        let validDependencyTypes = TargetType.validDependencies[targetType]!
        for dependency in target.dependencies {
            let dependencyName = dependencyName(of: dependency)
            // Shared fixtures are available to tests in every layer.
            if target.isTest && dependencyName == "TestResources" {
                continue
            }
            guard let dependencyType = targetTypes[dependencyName] else {
                continue
            }
            if !validDependencyTypes.contains(dependencyType) {
                fatalError("""

                Incorrect dependency.
                Target \(targetType.rawValue)\\\(target.name) shouldn't depend on \(dependencyType.rawValue)\\\(dependencyName).

                """)
            }
        }
    }
}

func dependencyName(of dependency: Target.Dependency) -> String {
    if case .byNameItem(name: let name, condition: _) = dependency {
        return name
    }
    return ""
}

/// Creates an empty test target that links all targets to produce an accurate code coverage.
func testTargetLinkingAllPackageTargets(_ targets: [Target]) -> Target {
    let nonTestTargets = targets.filter { !$0.isTest }
    return .testTarget(
        name: "AllTargetsTests",
        dependencies: nonTestTargets.map { .init(stringLiteral: $0.name) },
        path: "AllTargetsTests",
        swiftSettings: settings
    )
}

func libraries(from targets: [Target]) -> [PackageDescription.Product] {
    let nonTestTargets = targets.filter { !$0.isTest }
    return nonTestTargets.map {
        library($0.name)
    }
}
