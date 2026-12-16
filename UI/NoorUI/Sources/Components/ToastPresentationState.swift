//
//  ToastPresentationState.swift
//
//
//  Created by Mohamed Afifi on 2026-12-15.
//

import Foundation

/// Which toast is on screen, so a dismissal asked for one toast can't dismiss another.
///
/// A presentation slides in once and out once. The content it shows changes when a toast replaces
/// the showing one in place, which keeps the presentation.
struct ToastPresentationState {
    /// What a dismissal takes off screen once it runs.
    enum Dismissal: Equatable {
        /// The presentation, whatever it shows by then, as when the user swipes it away.
        case presentation(UUID)
        /// The content, unless a toast replaced it in the meantime, as when it times out or its action runs.
        case content(UUID)
    }

    /// The showing presentation, from `present()` until `didDismiss(presentationID:)`.
    private(set) var presentationID: UUID?
    /// The content the showing presentation shows, new each time a toast replaces it.
    private(set) var contentID: UUID?

    /// Whether a toast can replace the showing one in place: one shows and isn't leaving.
    var canReplace: Bool {
        presentationID != nil && dismissingPresentationID != presentationID
    }

    /// Starts a presentation and returns it with its first content.
    mutating func present() -> (presentationID: UUID, contentID: UUID) {
        let presentationID = UUID()
        let contentID = UUID()
        self.presentationID = presentationID
        self.contentID = contentID
        dismissingPresentationID = nil
        return (presentationID, contentID)
    }

    /// Marks the showing presentation's content as replaced and returns the new content, or `nil` when none shows.
    mutating func replaceContent() -> UUID? {
        guard presentationID != nil else {
            return nil
        }
        let contentID = UUID()
        self.contentID = contentID
        return contentID
    }

    /// Starts dismissing the showing presentation for `dismissal`. Returns `false`, changing nothing, when
    /// `dismissal` is for a toast no longer on screen or the presentation is already leaving.
    mutating func startDismissal(_ dismissal: Dismissal) -> Bool {
        guard let presentationID, dismissingPresentationID != presentationID else {
            return false
        }
        switch dismissal {
        case .presentation(let id):
            guard id == presentationID else {
                return false
            }
        case .content(let id):
            guard id == contentID else {
                return false
            }
        }
        dismissingPresentationID = presentationID
        return true
    }

    /// Ends the presentation with `id` once it's off screen. Returns `false`, changing nothing, when it isn't
    /// the showing one.
    mutating func didDismiss(presentationID id: UUID) -> Bool {
        guard presentationID == id else {
            return false
        }
        presentationID = nil
        contentID = nil
        dismissingPresentationID = nil
        return true
    }

    // MARK: Private

    private var dismissingPresentationID: UUID?
}
