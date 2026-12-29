//
//  BookmarksHelpTests.swift
//

import HelpFeature
import Localization
import NoorUI
import QuranAnnotations
import QuranKit
import SwiftUI
import UIKit
import XCTest
@testable import AnnotationsService
@testable import BookmarksFeature
@testable import LegacyDataMigration

/// Where the Bookmarks tab points to the help center, who sees each pointer, and the page it opens.
@MainActor
final class BookmarksHelpTests: BookmarkCollectionsTestCase {
    // MARK: Internal

    override func setUp() async throws {
        try await super.setUp()
        BookmarksPreferences.reset()
        LegacyImportPreferences.reset()
    }

    override func tearDown() async throws {
        BookmarksPreferences.reset()
        LegacyImportPreferences.reset()
        try await super.tearDown()
    }

    // MARK: The Help button in the navigation bar

    func test_helpButton_opensWhichKindToUse_forSomeoneWithNothingFrom3_0() {
        var opened: [HelpTopic] = []
        let sut = makeSUT(openHelp: { opened.append($0) })

        sut.openTabHelp()

        XCTAssertEqual(opened, [.bookmarkHighlightCollectionOrNote])
    }

    func test_helpButton_opensWhatChanged_afterAnImportOfPageBookmarks() {
        LegacyImportPreferences.shared.hadPageBookmarks = true
        var opened: [HelpTopic] = []
        let sut = makeSUT(openHelp: { opened.append($0) })

        sut.openTabHelp()

        XCTAssertEqual(opened, [.bookmarksIn3_1])
    }

    func test_helpButton_opensWhatChanged_afterAnImportOfHighlights() {
        LegacyImportPreferences.shared.hadHighlights = true
        var opened: [HelpTopic] = []
        let sut = makeSUT(openHelp: { opened.append($0) })

        sut.openTabHelp()

        XCTAssertEqual(opened, [.bookmarksIn3_1])
    }

    func test_helpButton_followsAnImportThatArrivesLater() {
        let sut = makeSUT()
        XCTAssertEqual(sut.helpTopic, .bookmarkHighlightCollectionOrNote)

        LegacyImportPreferences.shared.hadPageBookmarks = true

        XCTAssertEqual(sut.helpTopic, .bookmarksIn3_1)
    }

    func test_helpButton_isInTheBar_besideEdit_andLeavesWhileEditing() async throws {
        try await addOldPageBookmarks()
        var opened: [HelpTopic] = []
        let sut = makeSUT(openHelp: { opened.append($0) })
        let viewController = BookmarkCollectionsViewController(viewModel: sut)
        XCTAssertEqual(barLabels(of: viewController), [l("help.title")], "Before there is anything to edit")

        let task = Task { await sut.start() }
        defer { task.cancel() }
        await waitUntil { self.barLabels(of: viewController).count == 2 }
        let help = try XCTUnwrap(viewController.navigationItem.rightBarButtonItems?.last)
        XCTAssertEqual(help.accessibilityLabel, l("help.title"))
        XCTAssertEqual(help.tintColor, .label)

        help.primaryAction?.performWithSender(nil, target: nil)
        XCTAssertEqual(opened, [.bookmarkHighlightCollectionOrNote])

        sut.editMode = .active
        await waitUntil { self.barLabels(of: viewController).count == 1 }
        XCTAssertNotEqual(viewController.navigationItem.rightBarButtonItem?.accessibilityLabel, l("help.title"))
    }

    // MARK: The card and the limit alert

    func test_whatChangedOnTheCard_opensTheTopicAboutTheUpdate_andKeepsTheCard() async throws {
        LegacyImportPreferences.shared.hadPageBookmarks = true
        try await addOldPageBookmarks()
        var opened: [HelpTopic] = []
        let sut = makeSUT(openHelp: { opened.append($0) })
        let task = Task { await sut.start() }
        defer { task.cancel() }
        await waitUntil { sut.showsOldPageBookmarksTip }

        sut.openWhatChanged()

        XCTAssertEqual(opened, [.bookmarksIn3_1])
        XCTAssertTrue(sut.showsOldPageBookmarksTip)
    }

    func test_learnMoreOnTheLimitAlert_opensWhichKindToUse() {
        var opened: [HelpTopic] = []
        let sut = makeSUT(openHelp: { opened.append($0) })

        sut.openReadingBookmarkLimitHelp()

        XCTAssertEqual(opened, [.bookmarkHighlightCollectionOrNote])
    }

    // MARK: The first line of Old Page Bookmarks

    func test_oldPageBookmarksLine_linksToWhatChanged() async throws {
        try await addOldPageBookmarks()
        var opened: [HelpTopic] = []
        let sut = try await makeAyahSet(named: AyahBookmarkCollection.oldPageBookmarksName, openHelp: { opened.append($0) })
        XCTAssertEqual(sut.content.header?.helpTopic, .bookmarksIn3_1)

        sut.openHeaderHelp()

        XCTAssertEqual(opened, [.bookmarksIn3_1])
    }

    func test_aCollectionOfTheUsersOwn_hasNoLineAndOpensNothing() async throws {
        _ = try await makeService().createCollection(named: "Duas")
        var opened: [HelpTopic] = []
        let sut = try await makeAyahSet(named: "Duas", openHelp: { opened.append($0) })
        XCTAssertNil(sut.content.header)

        sut.openHeaderHelp()

        XCTAssertEqual(opened, [])
    }

    // MARK: Private

    private func barLabels(of viewController: UIViewController) -> [String?] {
        (viewController.navigationItem.rightBarButtonItems ?? []).map { $0.accessibilityLabel ?? $0.title }
    }

    private func addOldPageBookmarks() async throws {
        let service = makeService()
        _ = try await service.createCollection(named: AyahBookmarkCollection.oldPageBookmarksName)
        let collection = try await storedCollection(named: AyahBookmarkCollection.oldPageBookmarksName)
        let ayah = try XCTUnwrap(AyahNumber(quran: .hafsMadani1405, sura: 1, ayah: 1))
        try await service.addAyahBookmarkToCollection(collectionId: collection.collection.id, ayah: ayah)
    }

    private func makeAyahSet(
        named name: String,
        openHelp: @escaping (HelpTopic) -> Void
    ) async throws -> AyahSetViewModel {
        let stored = try await storedCollections { $0.contains { $0.collection.name == name } }
        let collection = try XCTUnwrap(
            AyahBookmarkCollectionService.collections(from: stored, quran: .hafsMadani1405).first { $0.name == name }
        )
        return AyahSetViewModel(
            dataSource: BookmarkCollectionAyahSetDataSource(collection: collection, service: makeService()),
            quranTextDataService: makeQuranTextDataService(),
            navigateToAyah: { _ in },
            openHelp: openHelp,
            dataSourceDeleted: {}
        )
    }
}
