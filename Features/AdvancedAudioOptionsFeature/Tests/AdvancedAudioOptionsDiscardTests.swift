//
//  AdvancedAudioOptionsDiscardTests.swift
//

import Localization
import QueuePlayer
import QuranAudio
import QuranAudioKit
import QuranKit
import QuranTextKit
import ReciterListFeature
import UIKit
import UIx
import XCTest
@testable import AdvancedAudioOptionsFeature

@MainActor
final class AdvancedAudioOptionsDiscardTests: XCTestCase {
    // MARK: Internal

    override func setUp() async throws {
        try await super.setUp()
        originalAudioEnd = AudioPreferences.shared.audioEnd
        originalPlaybackRate = AudioPreferences.shared.playbackRate
        originalDimsOtherAyahs = QuranContentStatePreferences.shared.dimsOtherAyahs
        AudioPreferences.shared.audioEnd = .juz
        AudioPreferences.shared.playbackRate = 1
    }

    override func tearDown() async throws {
        if let originalAudioEnd {
            AudioPreferences.shared.audioEnd = originalAudioEnd
        }
        AudioPreferences.shared.playbackRate = originalPlaybackRate
        QuranContentStatePreferences.shared.dimsOtherAyahs = originalDimsOtherAyahs
        try await super.tearDown()
    }

    // MARK: - Unmodified

    func test_hasChanges_isFalse_onOpening() {
        XCTAssertFalse(makeSUT().hasChanges)
    }

    func test_hasChanges_isFalse_onOpening_whenPlayUpToIsDeduced() {
        // Al-Fatihah ends the surah, not the saved juz'.
        let alFatihah = quran.suras[0]
        let sut = makeSUT(start: alFatihah.firstVerse, end: alFatihah.lastVerse)

        XCTAssertEqual(sut.endAt, .surah)
        XCTAssertFalse(sut.hasChanges)
    }

    func test_hasChanges_isFalse_onOpening_whenEndIsBeforeStart() {
        let sut = makeSUT(start: ayah(2, 10), end: ayah(2, 5))

        XCTAssertEqual(sut.toVerse, ayah(2, 10))
        XCTAssertFalse(sut.hasChanges)
    }

    // MARK: - Changes

    func test_hasChanges_isTrue_afterEachEdit() {
        let edits: [(name: String, edit: (AdvancedAudioOptionsViewModel) -> Void)] = [
            ("reciter", { $0.onSelectedReciterChanged(to: self.reciter(id: 2)) }),
            ("from", { $0.updateFromVerseTo(self.ayah(2, 3)) }),
            ("to", { $0.updateToVerseTo(self.ayah(2, 7)) }),
            ("play up to", { $0.selectPlayUpTo(.surah) }),
            ("verse runs", { $0.verseRuns = .finite(2) }),
            ("list runs", { $0.listRuns = .indefinite }),
            ("verse delay", { $0.verseDelay = .half }),
            ("repetition delay", { $0.repetitionDelay = .fiveSeconds }),
            ("playback rate", { $0.updatePlaybackRate(to: 1.25) }),
        ]

        for (name, edit) in edits {
            let sut = makeSUT()
            edit(sut)
            XCTAssertTrue(sut.hasChanges, name)
        }
    }

    func test_hasChanges_isTrue_whenOnlyPlayUpToChanges() {
        // Juz' 29 ends with Al-Mursalat, so the surah and the juz' end at the same ayah.
        let alMursalat = quran.suras[76]
        let sut = makeSUT(start: alMursalat.firstVerse, end: alMursalat.lastVerse)
        XCTAssertEqual(sut.endAt, .juz)

        sut.selectPlayUpTo(.surah)

        XCTAssertEqual(sut.toVerse, alMursalat.lastVerse)
        XCTAssertTrue(sut.hasChanges)
    }

    func test_hasChanges_isFalse_afterRevertingEveryEdit() {
        let sut = makeSUT()

        sut.onSelectedReciterChanged(to: reciter(id: 2))
        sut.updateFromVerseTo(ayah(2, 3))
        sut.updateToVerseTo(ayah(2, 7))
        sut.verseRuns = .finite(2)
        sut.listRuns = .indefinite
        sut.verseDelay = .half
        sut.repetitionDelay = .fiveSeconds
        sut.updatePlaybackRate(to: 1.25)
        XCTAssertTrue(sut.hasChanges)

        sut.onSelectedReciterChanged(to: reciter(id: 1))
        sut.updateFromVerseTo(ayah(2, 2))
        sut.updateToVerseTo(ayah(2, 4))
        sut.verseRuns = .finite(1)
        sut.listRuns = .finite(1)
        sut.verseDelay = .none
        sut.repetitionDelay = .oneSecond
        sut.updatePlaybackRate(to: 1)
        XCTAssertFalse(sut.hasChanges)
    }

    func test_hasChanges_isFalse_afterRevertingPlayUpTo() {
        let start = ayah(2, 2)
        let sut = makeSUT(start: start, end: AudioEndLastAyahFinder(audioEnd: .juz).findLastAyah(startAyah: start))
        XCTAssertEqual(sut.endAt, .juz)

        sut.selectPlayUpTo(.page)
        XCTAssertTrue(sut.hasChanges)

        sut.selectPlayUpTo(.juz)
        XCTAssertFalse(sut.hasChanges)
    }

    func test_hasChanges_isFalse_afterRevertingTo_thoughPlayUpToIsNowCustom() {
        let alFatihah = quran.suras[0]
        let sut = makeSUT(start: alFatihah.firstVerse, end: alFatihah.lastVerse)

        sut.updateToVerseTo(ayah(1, 3))
        sut.updateToVerseTo(alFatihah.lastVerse)

        XCTAssertEqual(sut.endAt, .custom)
        XCTAssertFalse(sut.hasChanges)
    }

    func test_hasChanges_isFalse_afterChangingDimOtherAyahs() {
        let sut = makeSUT()

        sut.dimsOtherAyahs.toggle()

        XCTAssertFalse(sut.hasChanges)
    }

    // MARK: - Closing

    func test_close_withoutChanges_dismissesWithoutAsking() {
        let sut = makeSUT()
        let closing = observeClosing(of: sut)

        sut.close()

        XCTAssertTrue(closing.didDismiss)
        XCTAssertFalse(closing.didAsk)
    }

    func test_close_withChanges_asksWithoutDismissing() {
        let sut = makeSUT()
        let closing = observeClosing(of: sut)
        sut.verseRuns = .finite(2)

        sut.close()

        XCTAssertTrue(closing.didAsk)
        XCTAssertFalse(closing.didDismiss)
    }

    func test_dismiss_withChanges_dismissesWithoutApplyingThem() {
        let sut = makeSUT()
        let closing = observeClosing(of: sut)
        sut.verseRuns = .finite(2)

        sut.dismiss()

        XCTAssertTrue(closing.didDismiss)
        XCTAssertNil(closing.updatedOptions)
    }

    func test_play_withChanges_appliesAndDismissesWithoutAsking() {
        let sut = makeSUT()
        let closing = observeClosing(of: sut)
        sut.verseRuns = .finite(2)

        sut.play()

        XCTAssertEqual(closing.updatedOptions?.verseRuns, .finite(2))
        XCTAssertTrue(closing.didDismiss)
        XCTAssertFalse(closing.didAsk)
    }

    func test_close_afterDiscarding_doesNotAskAgain() {
        let sut = makeSUT()
        let closing = observeClosing(of: sut)
        sut.verseRuns = .finite(2)

        sut.dismiss()
        sut.close()

        XCTAssertFalse(closing.didAsk)
    }

    // MARK: - View controller

    func test_close_withChanges_presentsTheQuestionOnce() throws {
        let viewModel = makeSUT()
        let listener = ClosingSpy()
        viewModel.listener = listener
        let sut = AdvancedAudioOptionsViewController(viewModel: viewModel)
        _ = try showNavigationController(of: sut)
        viewModel.verseRuns = .finite(2)

        viewModel.close()

        let alert = try XCTUnwrap(sut.presentedViewController as? UIAlertController)
        XCTAssertEqual(alert.title, l("notes.editor.discard.title"))
        XCTAssertFalse(listener.didDismiss)

        viewModel.close()

        XCTAssertIdentical(sut.presentedViewController, alert)
        XCTAssertNil(alert.presentedViewController)
    }

    func test_interactiveDismissal_isBlockedOnlyWithChanges() {
        let viewModel = makeSUT()
        let sut = AdvancedAudioOptionsViewController(viewModel: viewModel)
        let presentationController = UIPresentationController(presentedViewController: sut, presenting: nil)

        XCTAssertTrue(sut.presentationControllerShouldDismiss(presentationController))
        viewModel.verseRuns = .finite(2)
        XCTAssertFalse(sut.presentationControllerShouldDismiss(presentationController))
    }

    func test_attemptToDismiss_withChanges_asksWithoutDismissing() {
        let viewModel = makeSUT()
        let sut = AdvancedAudioOptionsViewController(viewModel: viewModel)
        let closing = observeClosing(of: viewModel)
        viewModel.verseRuns = .finite(2)

        sut.presentationControllerDidAttemptToDismiss(UIPresentationController(presentedViewController: sut, presenting: nil))

        XCTAssertTrue(closing.didAsk)
        XCTAssertFalse(closing.didDismiss)
    }

    func test_viewController_isNotRetainedByTheViewModel() {
        let viewModel = makeSUT()
        weak var weakViewController: UIViewController?

        autoreleasepool {
            let viewController = AdvancedAudioOptionsViewController(viewModel: viewModel)
            weakViewController = viewController
            XCTAssertNotNil(weakViewController)
        }

        XCTAssertNil(weakViewController)
    }

    func test_discardConfirmation_offersDiscardAndKeepEditing() {
        let alert = AdvancedAudioOptionsViewController(viewModel: makeSUT()).makeDiscardConfirmation()

        XCTAssertEqual(alert.preferredStyle, .actionSheet)
        XCTAssertEqual(alert.title, l("notes.editor.discard.title"))
        XCTAssertEqual(alert.actions.map(\.title), [l("notes.editor.discard.confirm"), l("notes.editor.discard.keep-editing")])
        XCTAssertEqual(alert.actions.map(\.style), [.destructive, .cancel])
    }

    func test_discardConfirmation_pointsAtClose_onTheMainScreen() throws {
        let sut = AdvancedAudioOptionsViewController(viewModel: makeSUT())
        let navigationController = try showNavigationController(of: sut)
        let navigationItem = try XCTUnwrap(navigationController.topViewController?.navigationItem)
        // SwiftUI may add the toolbar's items after its first layout.
        wait { !self.leadingItems(of: navigationItem).isEmpty }

        let alert = sut.makeDiscardConfirmation()
        let source = try XCTUnwrap(alert.popoverPresentationController?.barButtonItem)

        // Close is the only leading item.
        let leadingItems = leadingItems(of: navigationItem)
        XCTAssertEqual(leadingItems.count, 1)
        XCTAssertIdentical(source, leadingItems.first)
    }

    func test_discardConfirmation_pointsAtTheLeadingCorner_whenAScreenIsPushed() throws {
        let sut = AdvancedAudioOptionsViewController(viewModel: makeSUT())
        let navigationController = try showNavigationController(of: sut)
        navigationController.pushViewController(UIViewController(), animated: false)
        let navigationBar = navigationController.navigationBar

        for (direction, isLeft) in [(UISemanticContentAttribute.forceLeftToRight, true), (.forceRightToLeft, false)] {
            navigationBar.semanticContentAttribute = direction

            let alert = sut.makeDiscardConfirmation()
            let popover = try XCTUnwrap(alert.popoverPresentationController)

            XCTAssertNil(popover.barButtonItem)
            XCTAssertTrue(popover.sourceView === navigationBar)
            XCTAssertEqual(popover.sourceRect.midX < navigationBar.bounds.midX, isLeft)
        }
    }

    // MARK: Private

    private let quran = Quran.hafsMadani1405
    private var originalAudioEnd: AudioEnd?
    private var originalPlaybackRate: Float = 1
    private var originalDimsOtherAyahs = false

    private func ayah(_ sura: Int, _ ayah: Int) -> AyahNumber {
        AyahNumber(quran: quran, sura: sura, ayah: ayah)!
    }

    private func makeSUT() -> AdvancedAudioOptionsViewModel {
        makeSUT(start: ayah(2, 2), end: ayah(2, 4))
    }

    private func makeSUT(start: AyahNumber, end: AyahNumber) -> AdvancedAudioOptionsViewModel {
        AdvancedAudioOptionsViewModel(
            options: AdvancedAudioOptions(
                reciter: reciter(id: 1),
                start: start,
                end: end,
                verseRuns: .finite(1),
                listRuns: .finite(1)
            ),
            reciterListBuilder: ReciterListBuilder()
        )
    }

    private func reciter(id: Int) -> Reciter {
        Reciter(
            id: id,
            nameKey: "test",
            directory: "test",
            audioURL: URL(string: "http://example.com")!,
            audioType: .gapless(databaseName: "test"),
            hasGaplessAlternative: false,
            category: .arabic
        )
    }

    private func observeClosing(of viewModel: AdvancedAudioOptionsViewModel) -> ClosingSpy {
        let spy = ClosingSpy()
        viewModel.listener = spy
        viewModel.confirmDiscard = { spy.didAsk = true }
        return spy
    }

    /// Shows the sheet's content in a window, so SwiftUI creates its navigation controller.
    private func showNavigationController(of viewController: UIViewController) throws -> UINavigationController {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        window.rootViewController = viewController
        window.makeKeyAndVisible()
        window.layoutIfNeeded()
        addTeardownBlock { @MainActor in
            window.isHidden = true
        }

        wait { viewController.findViewController(ofType: UINavigationController.self) != nil }
        let navigationController = try XCTUnwrap(viewController.findViewController(ofType: UINavigationController.self))
        window.layoutIfNeeded()
        return navigationController
    }

    private func leadingItems(of navigationItem: UINavigationItem) -> [UIBarButtonItem] {
        if #available(iOS 16.0, *) {
            let items = navigationItem.leadingItemGroups.flatMap(\.barButtonItems)
            if !items.isEmpty {
                return items
            }
        }
        return navigationItem.leftBarButtonItems ?? []
    }

    private func wait(until condition: () -> Bool) {
        let deadline = Date(timeIntervalSinceNow: 2)
        while !condition(), Date() < deadline {
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.02))
        }
    }
}

@MainActor
private final class ClosingSpy: AdvancedAudioOptionsListener {
    var didAsk = false
    private(set) var updatedOptions: AdvancedAudioOptions?
    private(set) var didDismiss = false

    func updateAudioOptions(to newOptions: AdvancedAudioOptions) {
        updatedOptions = newOptions
    }

    func dismissAudioOptions() {
        didDismiss = true
    }
}
