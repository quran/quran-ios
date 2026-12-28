//
//  AdvancedAudioOptionsSheetTests.swift
//

import QueuePlayer
import QuranAudio
import QuranKit
import UIKit
import UIx
import XCTest
@testable import AdvancedAudioOptionsFeature

@MainActor
final class AdvancedAudioOptionsSheetTests: XCTestCase {
    // MARK: Internal

    /// By default a sheet covers the whole screen on an iPhone in landscape.
    func test_sheet_keepsItsOwnWidthInLandscape_whenAScreenIsPushed() throws {
        guard #available(iOS 17.0, *) else { throw XCTSkip("Trait overrides need iOS 17") }
        let listener = NoopListener()
        let sut = AdvancedAudioOptionsBuilder().build(withListener: listener, options: options)
        let sheet = try XCTUnwrap(sut.sheetPresentationController)
        showInLandscape(sut)
        XCTAssertTrue(sheet.prefersEdgeAttachedInCompactHeight)
        XCTAssertTrue(sheet.widthFollowsPreferredContentSizeWhenEdgeAttached)
        XCTAssertFalse(sheet.prefersPageSizing)
        XCTAssertEqual(sut.preferredContentSize.width, 400)

        let navigationController = try XCTUnwrap(sut.findViewController(ofType: UINavigationController.self))
        // The navigation controller takes on the size of the screen it shows. The reciter list isn't used here, since
        // it loads the reciters from the app's bundle.
        let screen = UIViewController()
        screen.preferredContentSize = CGSize(width: 600, height: 600)
        navigationController.pushViewController(screen, animated: false)
        settle()

        XCTAssertIdentical(navigationController.topViewController, screen)
        XCTAssertEqual(navigationController.preferredContentSize.width, 600)
        XCTAssertEqual(sut.preferredContentSize.width, 400)
    }

    // MARK: Private

    private var window: UIWindow?

    private var options: AdvancedAudioOptions {
        let sura = Quran.hafsMadani1405.suras[0]
        return AdvancedAudioOptions(
            reciter: Reciter(
                id: 1,
                nameKey: "test",
                directory: "test",
                audioURL: URL(string: "http://example.com")!,
                audioType: .gapless(databaseName: "test"),
                hasGaplessAlternative: false,
                category: .arabic
            ),
            start: sura.firstVerse,
            end: sura.lastVerse,
            verseRuns: .finite(1),
            listRuns: .finite(1)
        )
    }

    @available(iOS 17.0, *)
    private func showInLandscape(_ viewController: UIViewController) {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 844, height: 390))
        window.traitOverrides.verticalSizeClass = .compact
        window.rootViewController = viewController
        window.makeKeyAndVisible()
        self.window = window
        addTeardownBlock { @MainActor in
            window.isHidden = true
        }
        settle()
    }

    private func settle() {
        window?.layoutIfNeeded()
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.1))
    }
}

@MainActor
private final class NoopListener: AdvancedAudioOptionsListener {
    func updateAudioOptions(to newOptions: AdvancedAudioOptions) {}
    func dismissAudioOptions() {}
}
