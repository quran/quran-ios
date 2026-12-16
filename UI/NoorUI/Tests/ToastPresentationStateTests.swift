import XCTest
@testable import NoorUI

final class ToastPresentationStateTests: XCTestCase {
    func test_dismissalForReplacedContent_leavesTheReplacementShowing() throws {
        var state = ToastPresentationState()
        let (presentationID, replacedContentID) = state.present()
        let contentID = try XCTUnwrap(state.replaceContent())

        XCTAssertFalse(state.startDismissal(.content(replacedContentID)))
        XCTAssertTrue(state.canReplace)
        XCTAssertEqual(state.presentationID, presentationID)

        XCTAssertTrue(state.startDismissal(.content(contentID)))
    }

    func test_userDismissal_dismissesWhateverThePresentationShows() {
        var state = ToastPresentationState()
        let (presentationID, _) = state.present()
        _ = state.replaceContent()

        XCTAssertTrue(state.startDismissal(.presentation(presentationID)))
        XCTAssertFalse(state.canReplace, "A leaving toast can't be replaced in place.")
    }

    func test_earlierPresentationsDismissals_leaveALaterPresentationShowing() {
        var state = ToastPresentationState()
        let (earlierPresentationID, earlierContentID) = state.present()
        XCTAssertTrue(state.startDismissal(.content(earlierContentID)))
        XCTAssertTrue(state.didDismiss(presentationID: earlierPresentationID))
        let (presentationID, _) = state.present()

        XCTAssertFalse(state.startDismissal(.content(earlierContentID)))
        XCTAssertFalse(state.startDismissal(.presentation(earlierPresentationID)))
        XCTAssertFalse(state.didDismiss(presentationID: earlierPresentationID))
        XCTAssertEqual(state.presentationID, presentationID)
    }

    func test_presentation_startsDismissingOnce() {
        var state = ToastPresentationState()
        let (presentationID, contentID) = state.present()

        XCTAssertTrue(state.startDismissal(.content(contentID)))
        XCTAssertFalse(state.startDismissal(.presentation(presentationID)))
        XCTAssertFalse(state.startDismissal(.content(contentID)))
    }

    func test_withNothingShowing_nothingIsReplacedOrDismissed() {
        var state = ToastPresentationState()

        XCTAssertFalse(state.canReplace)
        XCTAssertNil(state.replaceContent())
        XCTAssertFalse(state.startDismissal(.presentation(UUID())))
    }
}
