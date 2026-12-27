import UIKit
import XCTest
@testable import NoteEditorFeature

@MainActor
final class NoteEditorSwipeDismissTests: NoteEditorTestCase {
    /// `dismissNoteEditor()` would dismiss the screen under the editor, which is already gone.
    func test_swipeDismissal_tellsTheListenerWithoutAskingToDismiss() {
        let sut = makeSUT(mode: .create(verses: [ayah(1)]))
        let listener = SwipeListenerSpy()
        sut.viewModel.listener = listener
        let viewController = NoteEditorViewController(viewModel: sut.viewModel)

        viewController.presentationControllerDidDismiss(
            UIPresentationController(presentedViewController: viewController, presenting: nil)
        )

        XCTAssertEqual(listener.interactiveDismissals, 1)
        XCTAssertEqual(listener.dismissRequests, 0)
    }
}

private final class SwipeListenerSpy: NoteEditorListener {
    private(set) var interactiveDismissals = 0
    private(set) var dismissRequests = 0

    func dismissNoteEditor() {
        dismissRequests += 1
    }

    func noteEditorDidDismissInteractively() {
        interactiveDismissals += 1
    }
}
