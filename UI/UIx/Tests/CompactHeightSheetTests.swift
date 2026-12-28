//
//  CompactHeightSheetTests.swift
//

import UIKit
import XCTest
@testable import UIx

@available(iOS 17.0, *)
@MainActor
final class CompactHeightSheetTests: XCTestCase {
    // MARK: Internal

    /// UIKit ignores a preferred size without a height, and page sizing ignores it altogether.
    func test_compactHeight_usesThePreferredWidth() throws {
        for style in styles {
            let sut = makeSUT(style: style)
            let sheet = try XCTUnwrap(sut.sheetPresentationController)

            show(sut, verticalSizeClass: .compact)

            XCTAssertTrue(sheet.prefersEdgeAttachedInCompactHeight)
            XCTAssertTrue(sheet.widthFollowsPreferredContentSizeWhenEdgeAttached)
            XCTAssertFalse(sheet.prefersPageSizing)
            XCTAssertEqual(sut.preferredContentSize.width, 400)
            XCTAssertGreaterThan(sut.preferredContentSize.height, 0)
        }
    }

    /// The unfolded iPhone Duo has a regular height, where any of these would change the sheet's width.
    func test_regularHeight_leavesTheSizeToTheSystem() throws {
        for style in styles {
            let sut = makeSUT(style: style)
            let sheet = try XCTUnwrap(sut.sheetPresentationController)

            show(sut, verticalSizeClass: .regular)

            XCTAssertFalse(sheet.widthFollowsPreferredContentSizeWhenEdgeAttached)
            XCTAssertEqual(sheet.prefersPageSizing, systemPageSizing(style: style))
            XCTAssertEqual(sut.preferredContentSize, .zero)
        }
    }

    func test_rotating_switchesBetweenTheTwo() throws {
        let sut = makeSUT(style: .pageSheet)
        let sheet = try XCTUnwrap(sut.sheetPresentationController)
        let window = show(sut, verticalSizeClass: .regular)

        for _ in 1 ... 2 {
            window.traitOverrides.verticalSizeClass = .compact
            window.layoutIfNeeded()
            XCTAssertEqual(sut.preferredContentSize.width, 400)
            XCTAssertFalse(sheet.prefersPageSizing)

            window.traitOverrides.verticalSizeClass = .regular
            window.layoutIfNeeded()
            XCTAssertEqual(sut.preferredContentSize, .zero)
            XCTAssertTrue(sheet.prefersPageSizing)
        }
    }

    // MARK: Private

    private let styles: [UIModalPresentationStyle] = [.automatic, .pageSheet]

    private func makeSUT(style: UIModalPresentationStyle) -> UIViewController {
        let viewController = UIViewController()
        viewController.modalPresentationStyle = style
        viewController.limitSheetWidthInCompactHeight()
        return viewController
    }

    private func systemPageSizing(style: UIModalPresentationStyle) -> Bool? {
        let viewController = UIViewController()
        viewController.modalPresentationStyle = style
        return viewController.sheetPresentationController?.prefersPageSizing
    }

    @discardableResult
    private func show(_ viewController: UIViewController, verticalSizeClass: UIUserInterfaceSizeClass) -> UIWindow {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 844, height: 844))
        window.traitOverrides.verticalSizeClass = verticalSizeClass
        window.rootViewController = viewController
        window.makeKeyAndVisible()
        window.layoutIfNeeded()
        addTeardownBlock { @MainActor in
            window.isHidden = true
        }
        return window
    }
}
