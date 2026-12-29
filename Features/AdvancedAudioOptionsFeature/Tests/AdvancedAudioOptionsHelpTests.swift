//
//  AdvancedAudioOptionsHelpTests.swift
//

import Foundation
import HelpFeature
import QuranAudio
import QuranKit
import ReciterListFeature
import XCTest
@testable import AdvancedAudioOptionsFeature

/// The "Learn more" link under Playback ayah range.
@MainActor
final class AdvancedAudioOptionsHelpTests: XCTestCase {
    // MARK: Internal

    func test_learnMore_opensTheHelpPageAboutAudioOptions() {
        var opened: [HelpTopic] = []
        let sut = makeSUT()
        sut.openHelp = { opened.append($0) }

        XCTAssertTrue(sut.canOpenHelp)
        sut.openAudioOptionsHelp()

        XCTAssertEqual(opened, [.audioOptions])
    }

    func test_sheetBuiltWithoutAWayToHelp_hasNoLink() {
        XCTAssertFalse(makeSUT().canOpenHelp)
    }

    // MARK: Private

    private func makeSUT() -> AdvancedAudioOptionsViewModel {
        let quran = Quran.hafsMadani1405
        return AdvancedAudioOptionsViewModel(
            options: AdvancedAudioOptions(
                reciter: Reciter(
                    id: 1,
                    nameKey: "test",
                    directory: "test",
                    audioURL: URL(string: "http://example.com")!,
                    audioType: .gapless(databaseName: "test"),
                    hasGaplessAlternative: false,
                    category: .arabic
                ),
                start: AyahNumber(quran: quran, sura: 1, ayah: 1)!,
                end: AyahNumber(quran: quran, sura: 1, ayah: 7)!,
                verseRuns: .finite(1),
                listRuns: .finite(1),
                verseDelay: .none
            ),
            reciterListBuilder: ReciterListBuilder()
        )
    }
}
