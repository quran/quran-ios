import AnnotationsService
import AppDependenciesFake
import MobileCoreTestSupport
import NoteEditorFeature
import QuranKit
import UIKit
import XCTest
@testable import NotesFeature

@MainActor
final class AyahNotesViewControllerTests: XCTestCase {
    private let database = MobileSyncTestDatabase.shared
    private let ayah = AyahNumber(quran: .hafsMadani1405, sura: 1, ayah: 1)!
    private var noteService: MobileSyncNoteService!

    override func setUp() async throws {
        try await super.setUp()
        try await database.reset()
        noteService = MobileSyncNoteService(quranDataService: database.quranDataService)
    }

    override func tearDown() async throws {
        try await database.reset()
        noteService = nil
        try await super.tearDown()
    }

    func test_cancellingTheFirstEditor_withNoNotes_closesTheSheetFromThePresenter() async {
        let (sut, presenter) = showPresentedSheet()

        sut.dismissNoteEditor()

        await waitUntil { presenter.dismissCount == 1 }
    }

    func test_swipingTheFirstEditorDown_withNoNotes_closesTheSheet() async {
        let (sut, presenter) = showPresentedSheet()

        sut.noteEditorDidDismissInteractively()

        await waitUntil { presenter.dismissCount == 1 }
    }

    func test_swipingTheFirstEditorDown_withAStoredNote_keepsTheSheet() async throws {
        try await noteService.createNote(body: "Already here", startAyah: ayah, endAyah: ayah)
        let (sut, presenter) = showPresentedSheet()

        sut.noteEditorDidDismissInteractively()

        await waitForClosingDecision()
        XCTAssertEqual(presenter.dismissCount, 0)
    }

    func test_swipingALaterEditorDown_withNoNotes_keepsTheSheet() async {
        let (sut, presenter) = showPresentedSheet()
        sut.noteEditorDidDismissInteractively()
        await waitUntil { presenter.dismissCount == 1 }

        // The spy left the sheet up, so this is a second editor.
        sut.noteEditorDidDismissInteractively()

        await waitForClosingDecision()
        XCTAssertEqual(presenter.dismissCount, 1)
    }

    // MARK: Private

    /// Shows the sheet over a presenter that counts dismissals. Presentations don't finish without a window scene,
    /// so the sheet opens its first editor, but UIKit doesn't show it.
    private func showPresentedSheet() -> (sut: AyahNotesViewController, presenter: PresenterSpy) {
        let sut = makeSUT()
        let presenter = PresenterSpy()
        showInWindow(presenter)
        presenter.present(UINavigationController(rootViewController: sut), animated: false)
        sut.viewDidAppear(false)
        return (sut, presenter)
    }

    private func makeSUT() -> AyahNotesViewController {
        AyahNotesViewController(
            viewModel: AyahNotesViewModel(verses: [ayah], noteService: noteService),
            noteEditorBuilder: NoteEditorBuilder(container: AppDependenciesFake()),
            presentsNewNote: true,
            addAction: {},
            editAction: { _ in }
        )
    }

    private func showInWindow(_ viewController: UIViewController) {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        window.rootViewController = viewController
        window.makeKeyAndVisible()
        window.layoutIfNeeded()
        addTeardownBlock { @MainActor in
            window.isHidden = true
        }
    }

    /// Long enough for the sheet to read the database and act on it, as the tests that close it wait for.
    private func waitForClosingDecision() async {
        _ = await AyahNotesViewModel(verses: [ayah], noteService: noteService).hasStoredNotes()
        try? await Task.sleep(nanoseconds: 200_000_000)
    }

    private func waitUntil(
        file: StaticString = #filePath,
        line: UInt = #line,
        _ condition: () -> Bool
    ) async {
        for _ in 0 ..< 200 {
            if condition() {
                return
            }
            try? await Task.sleep(nanoseconds: 10_000_000)
        }
        XCTFail("Condition was not met in time", file: file, line: line)
    }
}

private final class PresenterSpy: UIViewController {
    private(set) var dismissCount = 0

    override func dismiss(animated flag: Bool, completion: (() -> Void)? = nil) {
        dismissCount += 1
    }
}
