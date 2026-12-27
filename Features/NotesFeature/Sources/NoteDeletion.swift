//
//  NoteDeletion.swift
//

import Localization
import NoorUI
import QuranAnnotations
import SwiftUI

/// Deletes a note, then returns the toast that undoes it, or `nil` if it wasn't deleted.
typealias NoteDeletion = @MainActor @Sendable () async -> Toast?

extension View {
    /// Asks before deleting a note that Undo can't bring back, while `note` isn't `nil`.
    @MainActor
    func noteDeleteConfirmation(
        note: Binding<Note?>,
        delete: @escaping @MainActor (Note) async -> Void
    ) -> some View {
        alert(
            l("notes.delete-note.alert.title"),
            isPresented: Binding(
                get: { note.wrappedValue != nil },
                set: { isPresented in
                    if !isPresented {
                        note.wrappedValue = nil
                    }
                }
            ),
            presenting: note.wrappedValue
        ) { note in
            Button(l("button.cancel"), role: .cancel) {}
            Button(l("button.delete"), role: .destructive) {
                Task { await delete(note) }
            }
        } message: { _ in
            Text(l("notes.delete-note.alert.permanent"))
        }
    }
}
