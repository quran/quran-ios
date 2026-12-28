import AnalyticsFake
import AnnotationsService
import FeaturesSupport
import MobileCoreTestSupport
import QuranAnnotations
import QuranKit
import SwiftUI
import XCTest
@testable import ReadingBookmarkMenuFeature

/// Closing the list without Done, like when tapping outside its popover.
@MainActor
final class ReadingBookmarkMenuCloseTests: XCTestCase {
    override func setUp() async throws {
        try await super.setUp()
        try await database.reset()
        service = MobileSyncReadingBookmarkService(quranDataService: database.quranDataService)
    }

    override func tearDown() async throws {
        startTask?.cancel()
        service = nil
        try await database.reset()
        try await super.tearDown()
    }

    func test_closingTheListInEdit_savesTheTypedName() async throws {
        let sut = makeSUT()
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 320, height: 600))
        window.rootViewController = UIHostingController(rootView: ReadingBookmarkMenuView(viewModel: sut))
        window.makeKeyAndVisible()
        defer { window.isHidden = true }
        await waitUntil { !sut.items.isEmpty }
        sut.beginEditing()
        sut.draftNames[.teal] = " Khatmah "

        window.rootViewController = UIViewController()
        await waitUntil { sut.draftNames.isEmpty && !sut.isMutating }

        let name = try await storedName(in: .teal)
        XCTAssertEqual(name, "Khatmah")
    }

    func test_saveNamesOnClose_waitsForTheNameBeingSaved() async throws {
        let sut = makeSUT()
        startTask = await startMenu(sut)
        sut.beginEditing()
        sut.draftNames = [.teal: "Khatmah", .orange: "Review"]

        var closing: Task<Void, Never>?
        var savingChanges: [Bool] = []
        let observation = sut.$isMutating.dropFirst().sink { isMutating in
            savingChanges.append(isMutating)
            if isMutating, closing == nil {
                closing = Task { await sut.saveNamesOnClose() }
            }
        }
        defer { observation.cancel() }

        let submitted = await sut.saveNames(in: [.teal])
        await closing?.value

        XCTAssertTrue(submitted)
        XCTAssertEqual(savingChanges, [true, false, true, false], "One save should finish before the next starts")
        let names = try await [storedName(in: .teal), storedName(in: .orange)]
        XCTAssertEqual(names, ["Khatmah", "Review"])
    }

    func test_saveNamesOnClose_withAnEmptiedField_keepsTheStoredName() async throws {
        try await service.renameReadingBookmark(in: .teal, name: "Khatmah", quran: quran)
        let sut = makeSUT()
        startTask = await startMenu(sut)
        sut.beginEditing()
        sut.draftNames = [.teal: " ", .orange: "Review"]

        await sut.saveNamesOnClose()

        let names = try await [storedName(in: .teal), storedName(in: .orange)]
        XCTAssertEqual(names, ["Khatmah", "Review"])
    }

    func test_saveNamesOnClose_withoutTypedNames_changesNothing() async throws {
        try await service.renameReadingBookmark(in: .teal, name: "Khatmah", quran: quran)
        let original = try await storedReadingBookmark(in: .teal, service: service)
        let sut = makeSUT()
        startTask = await startMenu(sut)
        sut.beginEditing()

        await sut.saveNamesOnClose()

        let stored = try await storedReadingBookmark(in: .teal, service: service)
        XCTAssertEqual(stored, original)
    }

    // MARK: Private

    private let database = MobileSyncTestDatabase.shared
    private let quran = Quran.hafsMadani1405
    private var service: MobileSyncReadingBookmarkService!
    private var startTask: Task<Void, Never>?

    private func makeSUT() -> ReadingBookmarkMenuViewModel {
        ReadingBookmarkMenuViewModel(
            service: service,
            actions: ReadingBookmarkActions(service: service, likely: LikelyReadingBookmark()),
            target: .pages(quran.pages[4], [quran.pages[4]]),
            analytics: AnalyticsLibrarySpy(),
            add: { _, _ in },
            undoFailed: { XCTFail("Couldn't save: \($0)") }
        )
    }

    private func storedName(in slot: ReadingBookmarkSlot) async throws -> String? {
        try await storedReadingBookmark(in: slot, service: service)?.name
    }

    private func waitUntil(
        file: StaticString = #filePath,
        line: UInt = #line,
        _ condition: @escaping @MainActor () -> Bool
    ) async {
        let deadline = Date().addingTimeInterval(5)
        while Date() < deadline {
            if condition() {
                return
            }
            try? await Task.sleep(nanoseconds: 10_000_000)
        }
        XCTFail("Condition was not met in time", file: file, line: line)
    }
}
