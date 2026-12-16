import XCTest
@testable import NoorUI

final class ToastCountdownTests: XCTestCase {
    func test_unheld_timesOutAfterItsDuration() {
        let countdown = ToastCountdown(duration: 3, now: 100)

        XCTAssertEqual(countdown.deadline, 103)
    }

    func test_held_doesNotTimeOut() {
        var countdown = ToastCountdown(duration: 3, now: 100)

        countdown.hold(.voiceOverFocus, at: 101)

        XCTAssertNil(countdown.deadline)
    }

    func test_released_goesOnWithTheTimeLeft() {
        var countdown = ToastCountdown(duration: 3, now: 100)
        countdown.hold(.touch, at: 101)

        countdown.release(.touch, at: 110)

        XCTAssertEqual(countdown.deadline, 112)
    }

    func test_releasingOneHold_staysHeldByTheOther() {
        var countdown = ToastCountdown(duration: 3, now: 100)
        countdown.hold(.touch, at: 101)
        countdown.hold(.voiceOverFocus, at: 102)

        countdown.release(.touch, at: 103)

        XCTAssertNil(countdown.deadline)
    }

    func test_startedWhileHeld_countsItsWholeDurationOnceReleased() {
        var countdown = ToastCountdown(duration: 3, holds: [.voiceOverFocus], now: 100)

        countdown.release(.voiceOverFocus, at: 105)

        XCTAssertEqual(countdown.deadline, 108)
    }

    func test_releasingWhatDoesNotHoldIt_keepsTheDeadline() {
        var countdown = ToastCountdown(duration: 3, now: 100)

        countdown.release(.touch, at: 102)

        XCTAssertEqual(countdown.deadline, 103)
    }

    func test_heldPastItsDeadline_timesOutWhenReleased() {
        var countdown = ToastCountdown(duration: 3, now: 100)
        countdown.hold(.touch, at: 105)

        countdown.release(.touch, at: 106)

        XCTAssertEqual(countdown.deadline, 106)
    }
}
