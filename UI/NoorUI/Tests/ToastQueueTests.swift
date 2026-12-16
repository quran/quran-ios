import XCTest
@testable import NoorUI

final class ToastQueueTests: XCTestCase {
    func testRemovingAnotherToastLeavesTheShowingToastShowing() {
        let otherFeatureToast = Toast("Collection created")
        let bannerToast = Toast("Playing")
        var queue = ToastQueue<String>()
        queue.append(otherFeatureToast, to: "reader")
        _ = queue.showNext()

        queue.removeWaiting(id: bannerToast.id)

        XCTAssertEqual(queue.showing?.toast.id, otherFeatureToast.id)
    }

    func testRemovingAWaitingToastDropsIt() {
        let showing = Toast("Collection created")
        let downloading = Toast("Downloading")
        let playing = Toast("Playing")
        var queue = ToastQueue<String>()
        queue.append(showing, to: "reader")
        queue.append(downloading, to: "reader")
        queue.append(playing, to: "reader")
        _ = queue.showNext()

        queue.removeWaiting(id: downloading.id)
        queue.removeShowing()

        XCTAssertEqual(queue.showNext()?.toast.id, playing.id)
    }

    func testTheShowingToastStaysUntilRemovedThenTheNextShows() {
        let playing = Toast("Playing")
        let next = Toast("Collection created")
        var queue = ToastQueue<String>()
        queue.append(playing, to: "reader")
        queue.append(next, to: "bookmarks")
        _ = queue.showNext()

        queue.removeWaiting(id: playing.id)

        XCTAssertEqual(queue.showing?.toast.id, playing.id)
        XCTAssertNil(queue.showNext(), "The showing toast stays until it animates away.")
        queue.removeShowing()
        let shown = queue.showNext()
        XCTAssertEqual(shown?.toast.id, next.id)
        XCTAssertEqual(shown?.target, "bookmarks")
    }

    func test_replaceableToast_takesOverTheShowingToastInItsGroup() {
        let saved = readingBookmarkToast("Saved")
        let moved = readingBookmarkToast("Moved")
        var queue = ToastQueue<String>()
        queue.append(saved, to: "reader")
        _ = queue.showNext()

        let replaced = queue.replaceShowing(with: moved, to: "ayah menu")

        XCTAssertTrue(replaced)
        XCTAssertEqual(queue.showing?.toast.id, moved.id)
        XCTAssertEqual(queue.showing?.target, "ayah menu")
    }

    func test_replaceableToast_dropsTheWaitingToastsInItsGroup() {
        let showing = Toast("Collection created")
        let saved = readingBookmarkToast("Saved")
        let downloading = Toast("Downloading")
        let moved = readingBookmarkToast("Moved")
        var queue = ToastQueue<String>()
        queue.append(showing, to: "reader")
        _ = queue.showNext()
        queue.append(saved, to: "reader")
        queue.append(downloading, to: "reader")

        queue.append(moved, to: "reader")

        XCTAssertEqual(remainingToastIDs(after: &queue), [showing.id, downloading.id, moved.id])
    }

    func test_replaceableToast_waitsBehindAShowingToastOutsideItsGroup() {
        let showing = Toast("Collection created")
        let saved = readingBookmarkToast("Saved")
        var queue = ToastQueue<String>()
        queue.append(showing, to: "reader")
        _ = queue.showNext()

        let replaced = queue.replaceShowing(with: saved, to: "reader")

        XCTAssertFalse(replaced)
        XCTAssertEqual(queue.showing?.toast.id, showing.id)
    }

    func test_toastOutsideAGroup_queuesBehindEvenAnIdenticalToast() {
        let playing = Toast("Playing")
        let playingAgain = Toast("Playing")
        var queue = ToastQueue<String>()
        queue.append(playing, to: "reader")
        _ = queue.showNext()

        XCTAssertFalse(queue.replaceShowing(with: playingAgain, to: "reader"))
        queue.append(playingAgain, to: "reader")

        XCTAssertEqual(remainingToastIDs(after: &queue), [playing.id, playingAgain.id])
    }

    func test_replacingTheShowingToast_dropsTheWaitingToastsInItsGroup() {
        let saved = readingBookmarkToast("Saved")
        let downloading = Toast("Downloading")
        let moved = readingBookmarkToast("Moved")
        let removed = readingBookmarkToast("Removed")
        var queue = ToastQueue<String>()
        queue.append(saved, to: "reader")
        _ = queue.showNext()
        queue.append(downloading, to: "reader")
        queue.append(moved, to: "reader")

        _ = queue.replaceShowing(with: removed, to: "reader")

        XCTAssertEqual(remainingToastIDs(after: &queue), [removed.id, downloading.id])
    }

    // MARK: Private

    private func readingBookmarkToast(_ message: MultipartText) -> Toast {
        var toast = Toast(message, action: ToastAction(title: "Undo") {})
        toast.replacementGroup = .readingBookmark
        return toast
    }

    /// The showing toast's ID, then each waiting toast's, in the order they show.
    private func remainingToastIDs(after queue: inout ToastQueue<String>) -> [UUID] {
        var ids: [UUID] = []
        while let entry = queue.showing ?? queue.showNext() {
            ids.append(entry.toast.id)
            queue.removeShowing()
        }
        return ids
    }
}
