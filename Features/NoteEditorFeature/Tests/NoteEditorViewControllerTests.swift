import Localization
import UIKit
import XCTest
@testable import NoorUI
@testable import NoteEditorFeature

@MainActor
final class NoteEditorViewControllerTests: NoteEditorTestCase {
    func test_barShowsBeforeTheNoteLoads_withDoneWaitingForIt() async throws {
        let sut = makeSUT(mode: .create(verses: [ayah(1), ayah(2)]))
        let viewController = NoteEditorViewController(viewModel: sut.viewModel)
        viewController.loadViewIfNeeded()

        let item = try navigationItem(of: viewController)
        let title = try XCTUnwrap(item.titleView as? UILabel)
        let titleText = title.text
        XCTAssertNil(sut.viewModel.editableNote)
        XCTAssertEqual(title.accessibilityLabel, ("\(ayahRange: ayah(1) ... ayah(2))" as MultipartText).accessibilityText)
        XCTAssertEqual(item.leftBarButtonItem?.isEnabled, true)
        XCTAssertEqual(item.rightBarButtonItem?.isEnabled, false)

        _ = try await loadedNote(in: sut.viewModel)

        XCTAssertEqual(item.rightBarButtonItem?.isEnabled, true)
        XCTAssertTrue(item.titleView === title)
        XCTAssertEqual(title.text, titleText)
    }

    func test_bar_isOffWhileSaving() async throws {
        let sut = makeSUT(mode: .create(verses: [ayah(1)]))
        let viewController = NoteEditorViewController(viewModel: sut.viewModel)
        viewController.loadViewIfNeeded()
        let editableNote = try await loadedNote(in: sut.viewModel)
        editableNote.note = "A new note"
        let item = try navigationItem(of: viewController)
        var whileSaving: Task<[Bool?], Never>?
        let cancellable = sut.viewModel.$isSaving.filter { $0 }.sink { _ in
            whileSaving = Task { [item.leftBarButtonItem?.isEnabled, item.rightBarButtonItem?.isEnabled] }
        }
        defer { cancellable.cancel() }

        await sut.viewModel.commitEditsAndExit(dismissOnSave: true)

        let statesWhileSaving = await whileSaving?.value
        XCTAssertEqual(statesWhileSaving, [false, false])
        XCTAssertEqual(item.leftBarButtonItem?.isEnabled, true)
        XCTAssertEqual(item.rightBarButtonItem?.isEnabled, true)
    }

    /// UIKit drops an alert presented before the sheet finishes opening.
    func test_loadFailureBeforeTheEditorAppears_alertsOnceItDoesAndKeepsCancel() async throws {
        let note = try await createStoredNote(body: "Stored note")
        let sut = makeSUT(mode: .edit(note), quranFileURL: URL(fileURLWithPath: "/tmp/unavailable-quran-database"))
        let viewController = NoteEditorViewController(viewModel: sut.viewModel)
        viewController.loadViewIfNeeded()
        // Lets the editor's own load start first, so it also fails first.
        await Task.yield()
        _ = try? await sut.viewModel.fetchNote()
        await Task.yield()
        XCTAssertNil(viewController.presentedViewController)

        let window = show(viewController)
        defer { window.isHidden = true }
        viewController.viewDidAppear(false)
        for _ in 0 ..< 100 where viewController.presentedViewController == nil {
            try await Task.sleep(nanoseconds: 20_000_000)
        }

        let alert = try XCTUnwrap(viewController.presentedViewController as? UIAlertController)
        XCTAssertEqual(alert.title, l("error.dialog.title"))
        let item = try navigationItem(of: viewController)
        XCTAssertEqual(item.leftBarButtonItem?.isEnabled, true)
        XCTAssertEqual(item.rightBarButtonItem?.isEnabled, false)
        XCTAssertTrue(sut.viewModel.cancel())
        XCTAssertTrue(sut.listener.didDismiss)
    }

    func test_failedSave_alertsAndKeepsTheEditorOpen() async throws {
        let note = try await createStoredNote(body: "Stored note")
        let sut = makeSUT(mode: .edit(note))
        let viewController = NoteEditorViewController(viewModel: sut.viewModel)
        let window = show(viewController)
        defer { window.isHidden = true }
        let editableNote = try await loadedNote(in: sut.viewModel)
        editableNote.note = "Updated note"
        try await sut.noteService.removeNote(note)

        await sut.viewModel.commitEditsAndExit(dismissOnSave: true)

        let alert = try XCTUnwrap(viewController.presentedViewController as? UIAlertController)
        XCTAssertEqual(alert.title, l("error.dialog.title"))
        XCTAssertFalse(sut.listener.didDismiss)
    }

    func test_cancelWithChanges_asksToDiscardThem() async throws {
        let sut = makeSUT(mode: .create(verses: [ayah(1)]))
        let viewController = NoteEditorViewController(viewModel: sut.viewModel)
        let window = show(viewController)
        defer { window.isHidden = true }
        let editableNote = try await loadedNote(in: sut.viewModel)
        editableNote.note = "A new note"

        attemptToSwipeDown(viewController)

        XCTAssertTrue(viewController.presentedViewController is UIAlertController)
    }

    /// The text still differs from the note the editor opened with.
    func test_cancelWhileTheEditorClosesAfterSaving_doesNotAsk() async throws {
        let sut = makeSUT(mode: .create(verses: [ayah(1)]))
        let viewController = NoteEditorViewController(viewModel: sut.viewModel)
        let window = show(viewController)
        defer { window.isHidden = true }
        let editableNote = try await loadedNote(in: sut.viewModel)
        editableNote.note = "A new note"
        await sut.viewModel.commitEditsAndExit(dismissOnSave: true)

        attemptToSwipeDown(viewController)

        XCTAssertTrue(sut.listener.didDismiss)
        XCTAssertNil(viewController.presentedViewController)
    }

    // MARK: Private

    /// The note the editor itself loaded.
    private func loadedNote(in viewModel: NoteEditorViewModel) async throws -> EditableNote {
        for await note in viewModel.$editableNote.values {
            if let note {
                return note
            }
        }
        throw CancellationError()
    }

    private func show(_ viewController: UIViewController) -> UIWindow {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        window.rootViewController = viewController
        window.isHidden = false
        return window
    }

    /// Does what the Cancel button does.
    private func attemptToSwipeDown(_ viewController: NoteEditorViewController) {
        viewController.presentationControllerDidAttemptToDismiss(
            UIPresentationController(presentedViewController: viewController, presenting: nil)
        )
    }

    private func navigationItem(of viewController: UIViewController) throws -> UINavigationItem {
        let navigationController = try XCTUnwrap(viewController.children.first as? UINavigationController)
        return try XCTUnwrap(navigationController.topViewController).navigationItem
    }
}
