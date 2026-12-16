#if QURAN_SYNC
//
//  SyncActivity.swift
//
//
//  Created by Mohamed Afifi on 2026-10-28.
//

import Foundation
import MobileSync
import VLogging

/// What MobileSync says about syncing: the live status, the recent runs and the items that don't sync.
struct SyncActivity: Equatable {
    enum State: Equatable {
        case syncing
        /// The latest attempt failed for `reason`, and the sync tries again soon on its own.
        case retrying(MobileSyncRunError.Kind)
        /// The latest sync failed for `reason`, which is `nil` when it only couldn't send the local changes.
        case failed(MobileSyncRunError.Kind?)
        case synced(at: Date)
        case neverSynced
    }

    enum Change {
        case status(MobileSyncStatus)
        case runs([MobileSyncRun])
        case heldItems([MobileSyncHeldItem])
    }

    // MARK: Internal

    var status: MobileSyncStatus = .idle
    /// The newest first.
    var runs: [MobileSyncRun] = []
    var heldItems: [MobileSyncHeldItem] = []

    /// The status resets to idle at launch, so the stored runs fill in what it doesn't know.
    var state: State {
        if status == .syncing {
            return .syncing
        }
        if case .retrying(_, let error, _) = status {
            return .retrying(error.kind)
        }
        let latestRun = runs.first { $0.result != .cancelled }
        // The status can change before the history does, so a newer success outranks the latest run.
        if case .succeeded(let at) = status, latestRun.map({ $0.endedAt <= at }) ?? true {
            return .synced(at: lastSynced ?? at)
        }
        if case .failed(let failedAt, let error) = status, latestRun.map({ $0.endedAt <= failedAt }) ?? true {
            return .failed(error.kind)
        }
        switch latestRun?.result {
        case .failed:
            return .failed(latestRun?.error?.kind ?? .unknown)
        case .pulledOnly:
            // Pushes stay paused after a failure until a sync that sends the changes succeeds.
            return .failed(runs.first { $0.result == .failed }?.error?.kind)
        default:
            break
        }
        if let lastSynced {
            return .synced(at: lastSynced)
        }
        return .neverSynced
    }

    /// When a sync last succeeded.
    var lastSynced: Date? {
        let lastRun = runs.first { $0.result == .succeeded }?.endedAt
        guard case .succeeded(let at) = status else {
            return lastRun
        }
        return max(at, lastRun ?? at)
    }

    /// The held items the card and the Not syncing list show. Leaves out Favorites, which only a download links, and
    /// what waits on it, until a sync has succeeded.
    ///
    /// `lastSynced` comes from MobileSync's history, which keeps only the latest 100 runs, so it is `nil` again after
    /// 100 failed runs in a row. That's fine: the first successful sync linked Favorites, so nothing is left out.
    var shownHeldItems: [MobileSyncHeldItem] {
        guard lastSynced == nil else {
            return heldItems
        }
        return heldItems.filter { $0.reason != .notYetLinked && $0.waitingOn?.reason != .notYetLinked }
    }

    /// The held items a Not syncing list shows: every one when `showsEvery`, as the sign-out warning counts them,
    /// otherwise the ``shownHeldItems``.
    func listedHeldItems(showsEvery: Bool) -> [MobileSyncHeldItem] {
        showsEvery ? heldItems : shownHeldItems
    }

    /// Every held item the user can fix: the ones that don't just wait on another held item. Sign-out deletes them,
    /// so its warning counts these.
    var blockingItems: [MobileSyncHeldItem] {
        heldItems.filter { $0.waitingOn == nil }
    }

    /// The ``blockingItems`` that ``shownHeldItems`` keeps.
    var blockingShownItems: [MobileSyncHeldItem] {
        shownHeldItems.filter { $0.waitingOn == nil }
    }

    /// Follows MobileSync's status, runs and held items until the task iterating it is cancelled.
    static func changes(of service: MobileSyncDataService) -> AsyncStream<Change> {
        AsyncStream { continuation in
            let tasks = [
                forward(service.syncStatusSequence(), to: continuation, as: Change.status),
                forward(service.syncHistorySequence(), to: continuation, as: Change.runs),
                forward(service.heldItemsSequence(), to: continuation, as: Change.heldItems),
            ]
            continuation.onTermination = { _ in
                // Cancelling, not breaking out, stops MobileSync's collectors.
                tasks.forEach { $0.cancel() }
            }
        }
    }

    mutating func apply(_ change: Change) {
        switch change {
        case .status(let status):
            // Offline, MobileSync alternates between retrying and an attempt every second or so; showing each
            // attempt would flip the status and its button. A failing sync shows as retrying until it ends.
            if status == .syncing, case .retrying = self.status {
                return
            }
            self.status = status
        case .runs(let runs): self.runs = runs
        case .heldItems(let heldItems): self.heldItems = heldItems
        }
    }
}

/// Yields each value of `sequence` to `continuation` until cancelled. A failure stops only this sequence.
func forward<Element, Value>(
    _ sequence: MobileSyncAsyncSequence<Element>,
    to continuation: AsyncStream<Value>.Continuation,
    as transform: @escaping @Sendable (Element) -> Value
) -> Task<Void, Never> {
    Task {
        do {
            for try await element in sequence {
                continuation.yield(transform(element))
            }
        } catch is CancellationError {
            return
        } catch {
            logger.error("Quran Sync: stopped observing sync activity: \(error)")
        }
    }
}
#endif
