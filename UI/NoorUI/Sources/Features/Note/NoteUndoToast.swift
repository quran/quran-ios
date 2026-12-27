import Foundation
import Localization
import QuranAnnotations

/// The toast shown after deleting a note.
public enum NoteUndoToast {
    // MARK: Public

    /// - Parameter undo: Runs once, however often the button is tapped, so it can't restore the note twice.
    public static func deleted(_ note: Note, undo: @escaping () -> Void) -> Toast {
        var isUndone = false
        var toast = Toast(
            .text(l("notes.deleted")),
            subtitle: .text(excerpt(of: note.text)),
            icon: Toast.Icon(.notes),
            action: ToastAction(title: l("button.undo")) {
                guard !isUndone else {
                    return
                }
                isUndone = true
                undo()
            }
        )
        toast.replacementGroup = .note
        return toast
    }

    // MARK: Private

    private static let maximumExcerptLength = 80

    /// Enough of the text to recognize the note, since a toast shows, and VoiceOver reads, all of its subtitle.
    private static func excerpt(of text: String) -> String {
        let line = text.split(whereSeparator: \.isNewline).joined(separator: " ")
        guard line.count > maximumExcerptLength else {
            return line
        }
        return line.prefix(maximumExcerptLength).trimmingCharacters(in: .whitespaces) + "…"
    }
}
