//
//  ReciterListSheetTests.swift
//

import QuranAudio
import UIKit
import XCTest
@testable import ReciterListFeature

@MainActor
final class ReciterListSheetTests: XCTestCase {
    // MARK: Internal

    /// By default a sheet covers the whole screen on an iPhone in landscape.
    func test_standalone_keepsItsOwnWidthInLandscape() throws {
        guard #available(iOS 17.0, *) else { throw XCTSkip("Trait overrides need iOS 17") }
        let sut = makeSUT(standalone: true)
        let sheet = try XCTUnwrap(sut.sheetPresentationController)

        rotateToLandscape(sut)

        XCTAssertTrue(sheet.prefersEdgeAttachedInCompactHeight)
        XCTAssertTrue(sheet.widthFollowsPreferredContentSizeWhenEdgeAttached)
        XCTAssertFalse(sheet.prefersPageSizing)
        XCTAssertEqual(sut.preferredContentSize.width, 400)
    }

    /// A preferred size would reach the screen it is pushed in.
    func test_pushed_hasNoPreferredSizeInLandscape() throws {
        guard #available(iOS 17.0, *) else { throw XCTSkip("Trait overrides need iOS 17") }
        let sut = makeSUT(standalone: false)
        let sheet = try XCTUnwrap(sut.sheetPresentationController)

        rotateToLandscape(sut)

        XCTAssertFalse(sheet.prefersEdgeAttachedInCompactHeight)
        XCTAssertFalse(sheet.widthFollowsPreferredContentSizeWhenEdgeAttached)
        XCTAssertEqual(sut.preferredContentSize, .zero)
    }

    // MARK: Private

    private let listener = NoopListener()

    private func makeSUT(standalone: Bool) -> UIViewController {
        ReciterListBuilder().build(withListener: listener, standalone: standalone, selectedReciter: nil)
    }

    /// Doesn't show the list, which would load the reciters from the app's bundle.
    @available(iOS 17.0, *)
    private func rotateToLandscape(_ viewController: UIViewController) {
        viewController.traitOverrides.verticalSizeClass = .compact
        viewController.updateTraitsIfNeeded()
    }
}

@MainActor
private final class NoopListener: ReciterListListener {
    func onSelectedReciterChanged(to reciter: Reciter) {}
}
