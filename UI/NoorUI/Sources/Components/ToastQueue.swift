//
//  ToastQueue.swift
//
//
//  Created by Mohamed Afifi on 2026-11-08.
//

import Foundation

/// The toasts waiting to show, in order, the showing one first, each with where it shows, like its window scene.
struct ToastQueue<Target> {
    struct Entry {
        let toast: Toast
        let target: Target
    }

    /// The entry on screen, from when `showNext()` returns it until `removeShowing()`.
    var showing: Entry? {
        isShowing ? entries.first : nil
    }

    /// Queues `toast` behind the others, dropping the waiting toasts it replaces.
    mutating func append(_ toast: Toast, to target: Target) {
        removeWaiting { toast.replaces($0) }
        entries.append(Entry(toast: toast, target: target))
    }

    /// Swaps `toast` in for the showing toast when it replaces it, dropping the waiting toasts it replaces too.
    /// Returns `false`, changing nothing, when no toast shows or `toast` doesn't replace the showing one.
    mutating func replaceShowing(with toast: Toast, to target: Target) -> Bool {
        guard let showing, toast.replaces(showing.toast) else {
            return false
        }
        removeWaiting { toast.replaces($0) }
        entries[0] = Entry(toast: toast, target: target)
        return true
    }

    /// The entry to show next, now showing, or `nil` while one shows or none waits.
    mutating func showNext() -> Entry? {
        guard !isShowing, let next = entries.first else {
            return nil
        }
        isShowing = true
        return next
    }

    /// Removes the showing entry once it's off screen, so the next one can show.
    mutating func removeShowing() {
        guard isShowing else {
            return
        }
        entries.removeFirst()
        isShowing = false
    }

    /// Drops the waiting toasts with `id`. The showing toast stays until its presenter dismisses it
    /// and calls `removeShowing()`.
    mutating func removeWaiting(id: UUID) {
        removeWaiting { $0.id == id }
    }

    // MARK: Private

    private var entries: [Entry] = []
    private var isShowing = false

    private mutating func removeWaiting(where shouldRemove: (Toast) -> Bool) {
        let firstWaiting = isShowing ? 1 : 0
        entries[firstWaiting...].removeAll { shouldRemove($0.toast) }
    }
}
