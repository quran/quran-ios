//
//  NoteEditorView.swift
//  Quran
//
//  Created by Afifi, Mohamed on 12/20/20.
//  Copyright © 2020 Quran.com. All rights reserved.
//

import Localization
import QuranKit
import SwiftUI
import UIx

@MainActor
public struct NoteEditorView: View {
    // MARK: Lifecycle

    /// A nil `note` shows only the background, until the note loads.
    public init(
        note: EditableNote?,
        done: @escaping () -> Void,
        delete: AsyncAction?
    ) {
        self.note = note
        self.done = done
        self.delete = delete
    }

    // MARK: Public

    public var body: some View {
        ZStack {
            NoteEditorBackground()
            if let note {
                NoteEditorContent(note: note, delete: delete)
            }
        }
        .populateThemeStyle()
        // Like the Quran pages, the Quiet theme keeps its light colors here though its interface style is dark.
        .appearanceModeThemeColors()
    }

    // MARK: Internal

    let note: EditableNote?

    let done: () -> Void
    /// Nil hides Delete note, like for a note that was never saved.
    let delete: AsyncAction?
}

private struct NoteEditorBackground: View {
    @Environment(\.themeColors) private var themeColors

    var body: some View {
        themeColors.background.ignoresSafeArea()
    }
}

@MainActor
private struct NoteEditorContent: View {
    @ObservedObject var note: EditableNote

    let delete: AsyncAction?

    @Environment(\.locale) private var locale
    @Environment(\.themeColors) private var themeColors
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(spacing: 0) {
            if verticalSizeClass != .compact {
                quranDivider
                quranText
            }

            if verticalSizeClass != .compact {
                noteDivider
            }

            TextView(
                $note.note,
                editing: $note.editing,
                textColor: UIColor(themeColors.text)
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding()
            .onTapGesture { } // Prevent the parent tap gesture from dismissing the keyboard.
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            footer
        }
        .foregroundColor(themeColors.text)
        .contentShape(Rectangle())
        .onTapGesture {
            note.editing = false
        }
        .onAppear {
            note.editing = note.note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
    }

    private var quranText: some View {
        let text: MultipartText = "\(quran: note.ayahText, font: note.reading.quranFont, color: .clear, lineLimit: 2)"
        // Lay out inside the forced right-to-left direction so Arabic starts at the right edge in every language.
        return text
            .view(ofSize: .footnote, alignment: .leading)
            .foregroundColor(.secondaryLabel)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding()
            .environment(\.layoutDirection, .rightToLeft)
    }

    private var quranDivider: some View {
        sectionDivider {
            Text("✳︎")
                .font(.title3)
                .foregroundColor(themeColors.pageSeparatorLine)
                .accessibilityHidden(true)
        }
    }

    private var noteDivider: some View {
        sectionDivider {
            Text(l("notes.editor.note-divider"))
                .font(.footnote)
                .tracking(locale.isArabicLanguage ? 0 : 3)
                .foregroundColor(themeColors.secondaryText)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .layoutPriority(1)
        }
    }

    private var footer: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                // Side by side, the metadata would wrap at almost every word.
                VStack(alignment: .leading, spacing: 0) {
                    metadata
                        .padding(.top)
                        .padding(.bottom, delete == nil ? nil : 0)
                    deleteButton
                }
            } else {
                HStack(alignment: .firstTextBaseline) {
                    metadata
                        .padding(.vertical)
                    deleteButton
                }
            }
        }
        .font(.footnote)
        .padding(.horizontal)
        .background(themeColors.background)
        .overlay(alignment: .top) {
            thinDivider
        }
    }

    @ViewBuilder private var deleteButton: some View {
        if let delete {
            AsyncButton(tapPolicy: .ignoreWhileRunning, action: delete) {
                Text(l("notes.editor.delete"))
                    .foregroundColor(.red)
                    .fixedSize(horizontal: !dynamicTypeSize.isAccessibilitySize, vertical: true)
                    // The footer's own padding, inside the button, makes it tall enough to tap.
                    .padding(.vertical)
                    .contentShape(Rectangle())
            }
        }
    }

    private var metadata: some View {
        metadataText
            .foregroundColor(themeColors.secondaryText)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityLabel(Text(note.metadataAccessibilityLabel))
    }

    private var metadataText: Text {
        let wordsCount = Text(lFormat("notes.editor.words-count", note.wordCount))
        if note.editedSince.isEmpty {
            return wordsCount
        }

        return Text(lFormat("notes.editor.edited", note.editedSince)) + Text(l("sync.separator")) + wordsCount
    }

    private var thinDivider: some View {
        Divider()
            .overlay(themeColors.secondaryText.opacity(0.2))
    }

    private var dividerLine: some View {
        Rectangle()
            .fill(themeColors.pageSeparatorLine)
            .frame(height: 1)
    }

    private func sectionDivider(
        @ViewBuilder label: () -> some View
    ) -> some View {
        HStack(spacing: 16) {
            dividerLine
            label()
            dividerLine
        }
        .padding(.horizontal)
    }
}

@MainActor
private struct NoteEditorPreview: View {
    var body: some View {
        let verses = Quran.hafsMadani1405.suras[15].verses
        NoteEditorView(
            note: EditableNote(
                ayahRanges: [verses[34] ... verses[35]],
                ayahText: "وَقَالَ ٱلَّذِينَ أَشْرَكُوا۟ لَوْ شَآءَ ٱللَّهُ مَا عَبَدْنَا مِن دُونِهِۦ مِن شَىْءٍ نَّحْنُ وَلَآ ءَابَآؤُنَا",
                reading: .hafs_1405,
                editedSince: Date(timeIntervalSince1970: 1).timeAgo(),
                note: "The “if Allah willed” excuse — the same argument every nation made. Cross-ref 6:148."
            ),
            done: {},
            delete: {}
        )
    }
}

#Preview {
    NoteEditorPreview()
}
