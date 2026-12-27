//
//  ReciterListViewControllerTests.swift
//

import ReciterService
import UIKit
import XCTest
@testable import ReciterListFeature

@MainActor
final class ReciterListViewControllerTests: XCTestCase {
    func test_supportsLandscape() {
        let sut = ReciterListViewController(
            viewModel: ReciterListViewModel(
                standalone: true,
                currentReciter: nil,
                reciterRetriever: ReciterDataRetriever()
            )
        )

        XCTAssertTrue(sut.supportedInterfaceOrientations.contains(.landscape))
    }
}
