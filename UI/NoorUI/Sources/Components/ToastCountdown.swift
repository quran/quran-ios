//
//  ToastCountdown.swift
//
//
//  Created by Mohamed Afifi on 2026-12-15.
//

import Foundation

/// Counts down a toast's time on screen. It stops while anything holds the toast, like VoiceOver's focus
/// or a finger on it, and goes on with the time left once nothing does.
///
/// Instants are seconds on a clock that only moves forward, like the system uptime.
struct ToastCountdown {
    // MARK: Lifecycle

    init(duration: TimeInterval, holds: Set<Hold> = [], now: TimeInterval) {
        remaining = duration
        self.holds = holds
        runningSince = holds.isEmpty ? now : nil
    }

    // MARK: Internal

    /// What keeps a toast on screen while it lasts.
    enum Hold {
        case voiceOverFocus
        case touch
    }

    private(set) var holds: Set<Hold>

    /// When the toast times out, or `nil` while it's held.
    var deadline: TimeInterval? {
        runningSince.map { $0 + remaining }
    }

    mutating func hold(_ hold: Hold, at now: TimeInterval) {
        if let runningSince {
            remaining = max(0, remaining - (now - runningSince))
            self.runningSince = nil
        }
        holds.insert(hold)
    }

    mutating func release(_ hold: Hold, at now: TimeInterval) {
        guard holds.remove(hold) != nil, holds.isEmpty else {
            return
        }
        runningSince = now
    }

    // MARK: Private

    private var remaining: TimeInterval
    /// When the countdown last went on, or `nil` while it's held.
    private var runningSince: TimeInterval?
}
