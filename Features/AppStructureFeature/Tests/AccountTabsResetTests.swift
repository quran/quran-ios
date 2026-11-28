//
//  AccountTabsResetTests.swift
//
//
//  Created by Mohamed Afifi on 2026-11-28.
//

#if QURAN_SYNC
import AuthenticationClientFake
import UIKit
import XCTest
@testable import AppStructureFeature

@MainActor
final class AccountTabsResetTests: XCTestCase {
    // MARK: Internal

    func test_signingOut_returnsAccountDataTabsToTheirRoot() async throws {
        authenticationClient.authenticationStateValue = .authenticated
        let sut = makeSUT()

        try await authenticationClient.logout()

        await waitUntil { accountTab.viewControllers.count == 1 }
        XCTAssertEqual(otherTab.viewControllers.count, 2)
        withExtendedLifetime(sut) {}
    }

    func test_signingIn_returnsAccountDataTabsToTheirRoot() async throws {
        authenticationClient.authenticationStateAfterLogin = .authenticated
        let sut = makeSUT()

        try await authenticationClient.login(on: UIViewController())

        await waitUntil { accountTab.viewControllers.count == 1 }
        XCTAssertEqual(otherTab.viewControllers.count, 2)
        withExtendedLifetime(sut) {}
    }

    // MARK: Private

    private let authenticationClient = AuthenticationClientFake()
    private let accountTab = AccountTab(rootViewController: UIViewController())
    private let otherTab = UINavigationController(rootViewController: UIViewController())
    private let tabBarController = UITabBarController()

    private func makeSUT() -> AccountTabsReset {
        accountTab.pushViewController(UIViewController(), animated: false)
        otherTab.pushViewController(UIViewController(), animated: false)
        tabBarController.setViewControllers([accountTab, otherTab], animated: false)
        return AccountTabsReset(
            authenticationStateChanges: authenticationClient.authenticationStateChanges,
            tabBarController: tabBarController
        )
    }

    private func waitUntil(_ condition: () -> Bool) async {
        for _ in 0 ..< 200 where !condition() {
            await Task.yield()
            try? await Task.sleep(nanoseconds: 10_000_000)
        }
        XCTAssertTrue(condition())
    }
}

private final class AccountTab: UINavigationController, AccountDataTab {}
#endif
