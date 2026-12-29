//
//  ReciterListViewModelTests.swift
//

import Foundation
import HelpFeature
import QuranAudio
import ReciterService
import ReciterServiceFake
import SystemDependenciesFake
import XCTest
@testable import ReciterListFeature

@MainActor
final class ReciterListViewModelTests: XCTestCase {
    // MARK: Internal

    override func setUp() async throws {
        try await super.setUp()
        originalReciterId = preferences.lastSelectedReciterId
    }

    override func tearDown() async throws {
        preferences.lastSelectedReciterId = originalReciterId
        try await super.tearDown()
    }

    func test_start_ticksTheGivenReciter_overTheSavedOne() async {
        preferences.lastSelectedReciterId = Reciter.gappedReciter.id
        let sut = makeSUT(currentReciter: .gaplessReciter)

        await sut.start()

        XCTAssertEqual(sut.selectedReciter, .gaplessReciter)
    }

    func test_start_ticksTheSavedReciter_whenGivenNone() async {
        preferences.lastSelectedReciterId = Reciter.gaplessReciter.id
        let sut = makeSUT(currentReciter: nil)

        await sut.start()

        XCTAssertEqual(sut.selectedReciter, .gaplessReciter)
    }

    func test_missingReciterLine_opensTheHelpPageAboutAskingForAReciter() {
        var opened: [HelpTopic] = []
        let sut = makeSUT(currentReciter: nil)
        XCTAssertFalse(sut.canOpenHelp, "No line where help can't open")

        sut.openHelp = { opened.append($0) }
        XCTAssertTrue(sut.canOpenHelp)
        sut.openMissingReciterHelp()

        XCTAssertEqual(opened, [.requestReciterOrTranslation])
    }

    // MARK: Private

    private let preferences = ReciterPreferences.shared
    private var originalReciterId: Int!

    private func makeSUT(currentReciter: Reciter?) -> ReciterListViewModel {
        let bundle = SystemBundleFake()
        bundle.arrays = [
            "reciters.plist": [Reciter.gappedReciter, .gaplessReciter].map { $0.toPlistDictionary() } as NSArray,
        ]
        return ReciterListViewModel(
            standalone: false,
            currentReciter: currentReciter,
            reciterRetriever: ReciterDataRetriever(bundle: bundle)
        )
    }
}
