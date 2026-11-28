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

    /// The held items to show. A sync links Favorites to the server's copy, so MobileSync lists it as not yet linked,
    /// with the verses in it waiting on it, from the moment the first sync of an account starts until its download
    /// arrives. That clears on its own, so it shows only once a sync has succeeded and still didn't link it.
    var shownHeldItems: [MobileSyncHeldItem] {
        guard lastSynced == nil else {
            return heldItems
        }
        return heldItems.filter { $0.reason != .notYetLinked && $0.waitingOn?.reason != .notYetLinked }
    }

    /// The held items the user can fix: the shown ones that don't just wait on another held item.
    var blockingItems: [MobileSyncHeldItem] {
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
