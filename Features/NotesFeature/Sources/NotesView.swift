//
//  NotesView.swift
//
//
//  Created by Mohamed Afifi on 2023-07-15.
//

import Localization
import NoorUI
import QuranAnnotations
import QuranKit
import QuranLocalization
import QuranText
import SwiftUI
import UIx

@MainActor
struct NotesView: View {
    @StateObject var viewModel: NotesViewModel

    var body: some View {
        NotesViewUI(
            editMode: $viewModel.editMode,
            error: $viewModel.error,
            canRefresh: viewModel.canRefresh,
            refresh: { await viewModel.refresh() },
            notes: viewModel.filteredNotes,
            searchTerm: viewModel.searchTerm,
            quranFont: viewModel.reading.quranFont,
            showsHighlightsTip: viewModel.showsHighlightsTip,
            showsHighlightsMovedLine: viewModel.showsHighlightsMovedLine,
            highlightsSummary: viewModel.highlightsSummary,
            start: { await viewModel.start() },
            selectAction: { viewModel.navigateTo($0) },
            editAction: { viewModel.editNote($0) },
            deleteAction: { viewModel.deleteItem($0) },
            showHighlights: { viewModel.showHighlights() },
            dismissHighlightsTip: { viewModel.dismissHighlightsTip() },
            openWhatChanged: { viewModel.openWhatChanged() }
        )
        .noteDeleteConfirmation(note: $viewModel.notePendingDeletion) { await viewModel.deleteConfirmedNote($0) }
        .enableToastPresenter()
    }
}

@MainActor
private struct NotesViewUI: View {
    // MARK: Internal

    @Binding var editMode: EditMode
    @Binding var error: Error?

    let canRefresh: Bool
    let refresh: AsyncAction
    let notes: [NoteItem]
    let searchTerm: String
    let quranFont: QuranFont
    let showsHighlightsTip: Bool
    let showsHighlightsMovedLine: Bool
    let highlightsSummary: NotesHighlightsSummary?

    let start: AsyncAction
    let selectAction: ItemAction<NoteItem>
    let editAction: ItemAction<NoteItem>
    let deleteAction: @MainActor @Sendable (NoteItem) -> NoteDeletion?
    let showHighlights: () -> Void
    let dismissHighlightsTip: () -> Void
    let openWhatChanged: () -> Void

    var body: some View {
        content
            .background(Color.systemGroupedBackground.ignoresSafeArea())
    }

    private var content: some View {
        Group {
            if notes.isEmpty {
                if isSearching {
                    noResults
                } else {
                    scrollableNoData
                }
            } else {
                NoorList {
                    if showsTip {
                        Section {
                            highlightsTip
                                .tipCardListRow()
                        }
                    }
                    NoorSection(
                        footer: showsHighlightsMovedLine ? l("notes.no-data.highlights.text") : nil,
                        footerLink: NoorTextLink(l("bookmarks.what-changed"), action: openWhatChanged),
                        notes,
                        onDelete: { delete($0) }
                    ) { note in
                        listItem(note)
                            .listRowInsets(.init(top: 6, leading: 0, bottom: 6, trailing: 0))
                            .listRowBackground(Color.clear)
                            .listRowSeparator(.hidden)
                    }
                }
                .animation(reduceMotion ? nil : NoorAnimation.standard, value: showsTip)
                .refreshable(isEnabled: canRefresh, action: refresh)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .task { await start() }
        .errorAlert(error: $error)
        .environment(\.editMode, $editMode)
    }

    // MARK: Private

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.showToast) private var showToast

    @ScaledMetric private var highlightsSpacing = 12.0
    // Scaled with Dynamic Type inside ``HighlightPaletteIcon``.
    private let highlightsTipIconSize = 24.0
    private let highlightsMovedIconSize = 28.0
    @ScaledMetric private var highlightsCornerRadius = 20.0
    @ScaledMetric private var highlightsMaxWidth = 320.0

    private var isSearching: Bool {
        !searchTerm.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var showsTip: Bool {
        showsHighlightsTip && !isSearching
    }

    private var noData: some View {
        VStack {
            NoorListEmptyState(
                title: noDataTitle,
                text: noDataText,
                image: .notes,
                style: .prominent(imageColor: .accentColor)
            )

            if let highlightsSummary {
                highlightsMoved(highlightsSummary)
            }
        }
    }

    private var highlightsTip: some View {
        TipCard(
            title: l("notes.highlights-tip.title"),
            text: l("notes.highlights-tip.text"),
            action: TipCard.Action(l("notes.highlights.show"), perform: showHighlights),
            link: TipCard.Action(l("bookmarks.what-changed"), perform: openWhatChanged),
            dismiss: dismissHighlightsTip
        ) {
            // The palette upgraders remember from the 3.0 ayah menu, not their own colors.
            HighlightPaletteIcon(size: highlightsTipIconSize)
        }
    }

    private func highlightsMoved(_ summary: NotesHighlightsSummary) -> some View {
        VStack(spacing: highlightsSpacing) {
            HighlightPaletteIcon(colors: summary.colors, size: highlightsMovedIconSize)
                .accessibilityHidden(true)

            Text(l("notes.no-data.highlights.text"))
                .font(.subheadline)
                .foregroundStyle(Color.secondaryLabel)
                .multilineTextAlignment(.center)

            AccentCapsuleButton(l("notes.highlights.show"), action: showHighlights)

            if summary.wereListedInNotes {
                QuietLinkButton(l("bookmarks.what-changed"), action: openWhatChanged)
            }
        }
        .padding()
        .frame(maxWidth: highlightsMaxWidth)
        .background(
            Color.secondarySystemGroupedBackground,
            in: RoundedRectangle(cornerRadius: highlightsCornerRadius, style: .continuous)
        )
        .padding(.horizontal)
    }

    /// Keeps ``noData`` centered, scrolls it when it doesn't fit, and hosts pull-to-refresh.
    private var scrollableNoData: some View {
        GeometryReader { proxy in
            ScrollView {
                noData
                    .frame(minWidth: proxy.size.width, minHeight: proxy.size.height)
            }
            .refreshable(isEnabled: canRefresh, action: refresh)
        }
    }

    private var noDataTitle: String {
        l("notes.sync.no-data.title")
    }

    private var noDataText: String {
        l("notes.sync.no-data.text")
    }

    private var noResults: some View {
        DataUnavailableView(
            title: lFormat("notes.search.no-results.title", searchTerm),
            text: l("notes.search.no-results.text"),
            image: .search
        )
    }

    private func listItem(_ item: NoteItem) -> some View {
        let note = item.note
        let ayah = note.startAyah
        let page = ayah.page
        let noteText = item.noteText.trimmingCharacters(in: .whitespacesAndNewlines)
        return NoteCard(
            reference: subheadingText(for: item),
            location: "\(page.startJuz.localizedName) · \(page.localizedName)",
            quranText: quranText(item),
            noteText: noteText.isEmpty ? nil : titleText(for: noteText),
            modifiedDate: note.modifiedDate.timeAgo(),
            editAccessibilityHint: l("ayah.menu.edit-note"),
            selectAction: { selectAction(item) },
            editAction: { editAction(item) }
        )
    }

    private func delete(_ item: NoteItem) -> AsyncAction? {
        guard let deletion = deleteAction(item) else {
            return nil
        }
        return {
            if let toast = await deletion() {
                showToast?(toast)
            }
        }
    }

    private func highlightRanges(in text: String) -> [HighlightingRange] {
        let term = searchTerm.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !term.isEmpty,
              let range = text.range(of: term, options: .caseInsensitive)
        else {
            return []
        }
        return [HighlightingRange(range, fontWeight: .heavy)]
    }

    private func titleText(for noteText: String) -> MultipartText {
        let ranges = highlightRanges(in: noteText)
        if ranges.isEmpty {
            return .text(noteText)
        }
        return "\(noteText, highlighting: ranges)"
    }

    private func subheadingText(for item: NoteItem) -> MultipartText {
        let note = item.note
        // A note from Quran.com can span suras; search matches any of them, so emphasize when any matches.
        let suras = Set(note.verses.map(\.sura))
        let emphasizesSura = suras.contains { !highlightRanges(in: $0.localizedName()).isEmpty }
        let ayahText: MultipartText = "\(ayah: note.startAyah, emphasizingSura: emphasizesSura)"
        if let additionalVersesText = item.additionalVersesText {
            return "\(ayahText) \(additionalVersesText)"
        } else {
            return ayahText
        }
    }

    private func quranText(_ item: NoteItem) -> MultipartText? {
        guard let text = item.quranText else {
            return nil
        }
        return "\(quran: text, font: quranFont, color: .clear, lineLimit: 2)"
    }
}

private struct NotesEmptyPreview: View {
    @State private var editMode: EditMode = .inactive
    @State private var error: Error?

    var highlightsSummary: NotesHighlightsSummary?

    var body: some View {
        NavigationView {
            NotesViewUI(
                editMode: $editMode,
                error: $error,
                canRefresh: false,
                refresh: {},
                notes: [],
                searchTerm: "",
                quranFont: .uthmanicHafs,
                showsHighlightsTip: false,
                showsHighlightsMovedLine: false,
                highlightsSummary: highlightsSummary,
                start: {},
                selectAction: { _ in },
                editAction: { _ in },
                deleteAction: { _ in nil },
                showHighlights: {},
                dismissHighlightsTip: {},
                openWhatChanged: {}
            )
            .navigationTitle(l("tab.notes"))
        }
    }
}

#Preview("Empty") {
    NotesEmptyPreview()
}

#Preview("Empty with highlights") {
    NotesEmptyPreview(
        highlightsSummary: NotesHighlightsSummary(colors: [.yellow, .green, .blue], wereListedInNotes: true)
    )
}
