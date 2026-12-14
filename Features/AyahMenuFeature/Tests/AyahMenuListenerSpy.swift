#if QURAN_SYNC
import QuranKit
import UIKit
@testable import AyahMenuFeature

@MainActor
final class AyahMenuListenerSpy: AyahMenuListener {
    private(set) var bookmarkedVerses: [AyahNumber]?
    private(set) var shownNoteVerses: [AyahNumber]?
    private(set) var isAddingNewNote = false
    private(set) var didDismiss = false
    private(set) var sharedLines: [String]?
    private(set) var shownErrors: [Error] = []
    private(set) var readingBookmarkMenuAyah: AyahNumber?
    /// Runs when the menu is dismissed, to observe what happened by then.
    var onDismiss: (() -> Void)?

    func dismissAyahMenu() {
        didDismiss = true
        onDismiss?()
    }

    func playAudio(_ from: AyahNumber, to: AyahNumber?, repeatVerses: Bool) {}

    func shareText(_ lines: [String], in sourceView: UIView, at point: CGPoint) {
        sharedLines = lines
    }

    func showError(_ error: Error) {
        shownErrors.append(error)
    }

    func showTranslation(_ verses: [AyahNumber]) {}
    func deleteNotes(in verses: [AyahNumber]) async {}

    func showNotes(for verses: [AyahNumber], addingNewNote: Bool) async {
        shownNoteVerses = verses
        isAddingNewNote = addingNewNote
    }

    func showCollectionEditor(for verses: [AyahNumber]) {
        bookmarkedVerses = verses
    }

    func showReadingBookmarkMenu(for ayah: AyahNumber, in sourceView: UIView, at point: CGPoint) {
        readingBookmarkMenuAyah = ayah
    }
}
#endif
