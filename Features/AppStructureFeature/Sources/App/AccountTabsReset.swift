//
//  AccountTabsReset.swift
//  QuranEngine
//
//  Created by Mohamed Afifi on 2026-11-28.
//

#if QURAN_SYNC
import AuthenticationClient
import Combine
import UIKit

/// A tab whose pushed screens show the signed-in account's data.
protocol AccountDataTab: UINavigationController {}

extension BookmarksTabViewController: AccountDataTab {}

/// Returns account data tabs to their root after signing in or out, so no pushed screen keeps showing the
/// previous account's data.
@MainActor
final class AccountTabsReset {
    // MARK: Lifecycle

    init(authenticationStateChanges: AnyPublisher<AuthenticationState, Never>, tabBarController: UITabBarController) {
        self.tabBarController = tabBarController
        cancellable = authenticationStateChanges
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.returnAccountDataTabsToRoot() }
    }

    // MARK: Private

    private weak var tabBarController: UITabBarController?
    private var cancellable: AnyCancellable?

    private func returnAccountDataTabsToRoot() {
        for case let tab as AccountDataTab in tabBarController?.viewControllers ?? [] {
            tab.popToRootViewController(animated: false)
        }
    }
}
#endif
