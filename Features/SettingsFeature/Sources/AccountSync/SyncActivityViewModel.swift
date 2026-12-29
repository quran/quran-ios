//
//  SyncActivityViewModel.swift
//
//
//  Created by Mohamed Afifi on 2026-10-28.
//

import Foundation
import HelpFeature
import MobileCore
import VLogging

@MainActor
final class SyncActivityViewModel: ObservableObject {
    // MARK: Lifecycle

    init(
        quranDataService: MobileSyncDataService,
        showsEveryHeldItem: Bool,
        editor: HeldItemEditor,
        openHelp: @escaping (HelpTopic) -> Void
    ) {
        self.quranDataService = quranDataService
        self.showsEveryHeldItem = showsEveryHeldItem
        self.editor = editor
        self.openHelp = openHelp
    }

    // MARK: Internal

    /// Fixes the held items.
    let editor: HeldItemEditor
    /// Whether the list shows every held item, as the sign-out warning counted them, rather than the shown ones.
    let showsEveryHeldItem: Bool

    @Published private(set) var activity = SyncActivity()
    @Published private(set) var lookup = HeldItemLookup()

    var heldRows: [HeldItemRow] {
        HeldItemRow.rows(for: activity.listedHeldItems(showsEvery: showsEveryHeldItem), lookup: lookup)
    }

    /// Every run MobileSync keeps, the newest first.
    var runs: [SyncRunRow] {
        activity.runs.map { SyncRunRow($0) }
    }

    /// Follows the sync activity until the task is cancelled.
    func start() async {
        await withTaskGroup(of: Void.self) { group in
            group.addTask { await self.observeActivity() }
            group.addTask { await self.observeLookup() }
        }
    }

    func syncNow() {
        logger.info("Quran Sync: Sync now from Sync activity")
        quranDataService.triggerSync(immediately: true)
    }

    /// The link under the items that aren't syncing: the help page has a fix for each reason.
    func openNotSyncingHelp() {
        logger.info("Sync activity: open help about items that aren't syncing")
        openHelp(.notSyncing)
    }

    // MARK: Private

    /// Opens a help page over this screen.
    private let openHelp: (HelpTopic) -> Void
    private let quranDataService: MobileSyncDataService

    private func observeActivity() async {
        for await change in SyncActivity.changes(of: quranDataService) {
            activity.apply(change)
        }
    }

    private func observeLookup() async {
        for await change in HeldItemLookup.changes(of: quranDataService) {
            lookup.apply(change)
        }
    }
}
