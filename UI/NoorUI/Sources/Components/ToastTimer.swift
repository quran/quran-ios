//
//  ToastTimer.swift
//
//
//  Created by Mohamed Afifi on 2026-12-15.
//

import Foundation

/// Times a toast out, pausing while VoiceOver's focus or a finger holds it. Its owner cancels it
/// once the toast leaves.
@MainActor
final class ToastTimer {
    // MARK: Lifecycle

    init(duration: TimeInterval, timeout: @escaping () -> Void) {
        countdown = ToastCountdown(duration: duration, now: Self.now)
        self.timeout = timeout
        schedule()
    }

    // MARK: Internal

    /// Starts counting `duration` again for `timeout`, as when another toast takes over this one, keeping
    /// what holds it.
    func restart(duration: TimeInterval, timeout: @escaping () -> Void) {
        countdown = ToastCountdown(duration: duration, holds: countdown.holds, now: Self.now)
        self.timeout = timeout
        schedule()
    }

    func setHeld(_ isHeld: Bool, by hold: ToastCountdown.Hold) {
        guard isHeld != countdown.holds.contains(hold) else {
            return
        }
        if isHeld {
            countdown.hold(hold, at: Self.now)
        } else {
            countdown.release(hold, at: Self.now)
        }
        schedule()
    }

    func isHeld(by hold: ToastCountdown.Hold) -> Bool {
        countdown.holds.contains(hold)
    }

    func cancel() {
        scheduled?.cancel()
        scheduled = nil
    }

    // MARK: Private

    private var countdown: ToastCountdown
    private var timeout: () -> Void
    private var scheduled: Task<Void, Never>?

    private static var now: TimeInterval {
        ProcessInfo.processInfo.systemUptime
    }

    private func schedule() {
        cancel()
        guard let deadline = countdown.deadline else {
            return
        }
        let delay = max(0, deadline - Self.now)
        scheduled = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
            guard !Task.isCancelled else {
                return
            }
            self?.timeout()
        }
    }
}
