import XCTest
@testable import NoorUI

final class ToastDurationTests: XCTestCase {
    func test_messageAlone_showsTwoSeconds() {
        let toast = Toast("Downloading audio")

        XCTAssertEqual(toast.duration, 2)
    }

    func test_action_showsThreeSeconds() {
        let toast = Toast("Playing", action: ToastAction(title: "Modify") {})

        XCTAssertEqual(toast.duration, 3)
    }

    func test_subtitle_showsFourSeconds() {
        let toast = Toast("Sync is on", subtitle: "Your bookmarks stay up to date.")

        XCTAssertEqual(toast.duration, 4)
    }

    func test_subtitleWithAction_showsFourSeconds() {
        let toast = Toast(
            "Note saved",
            subtitle: "Sign in to see it on all your devices.",
            action: ToastAction(title: "Sign In") {}
        )

        XCTAssertEqual(toast.duration, 4)
    }

    func test_voiceOver_keepsAShortToastTenSeconds() {
        let toast = Toast("Downloading audio")

        XCTAssertEqual(toast.duration(isVoiceOverRunning: true), 10)
    }

    func test_withoutVoiceOver_keepsTheToastsOwnDuration() {
        let toast = Toast("Playing", action: ToastAction(title: "Modify") {})

        XCTAssertEqual(toast.duration(isVoiceOverRunning: false), 3)
    }
}
