import Localization
import XCTest
@testable import NoorUI

final class ToastVoiceOverAnnouncementTests: XCTestCase {
    func test_subtitleAndAction_followTheMessage() {
        let toast = Toast(
            "Reading bookmark removed",
            subtitle: "It was on page 3.",
            action: ToastAction(title: "Undo") {}
        )

        let separator = l("list.separator")
        XCTAssertEqual(
            toast.voiceOverAnnouncement,
            ["Reading bookmark removed", "It was on page 3.", lFormat("accessibility.toast.action", "Undo")]
                .joined(separator: separator)
        )
    }

    func test_quranIDAction_announcesTheNameVoiceOverReads() {
        let toast = Toast("Note saved", action: ToastAction(title: "Sign In", appearance: .quranID) {})

        XCTAssertEqual(
            toast.voiceOverAnnouncement,
            "Note saved" + l("list.separator") + lFormat("accessibility.toast.action", l("quran_id.sign_in"))
        )
    }
}
