import Localization
import NoorUI
import QuranKit
import QuranLocalization
import SwiftUI
import UIx

@MainActor
struct AyahSetView: View {
    init(viewModel: AyahSetViewModel) {
        _viewModel = StateObject(wrappedValue: viewModel)
    }

    @StateObject var viewModel: AyahSetViewModel

    var body: some View {
        AyahSetContentView(viewModel: viewModel)
            .task { await viewModel.start() }
            .collectionNameAlert(
                l("bookmarks.collections.rename"),
                state: $viewModel.nameAlert,
                name: $viewModel.pendingName,
                submit: { await viewModel.renamePending() }
            )
            .collectionDeleteConfirmation(
                isPresented: $viewModel.isPresentingDeleteConfirmation,
                delete: { await viewModel.deleteDataSource() }
            )
            .errorAlert(error: $viewModel.error)
            .environment(\.editMode, $viewModel.editMode)
    }
}

@MainActor
private struct AyahSetContentView: View {
    @ObservedObject var viewModel: AyahSetViewModel

    var body: some View {
        VStack {
            if viewModel.content.ayahs.isEmpty {
                emptyState
            } else {
                ayahList
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.systemGroupedBackground.ignoresSafeArea())
    }

    private var ayahList: some View {
        NoorList {
            Section {
                NoorListRows(
                    viewModel.entries,
                    onDelete: { entry in
                        { await viewModel.removeAyah(entry.ayah) }
                    }
                ) { entry in
                    ayahRow(entry)
                }
            } header: {
                if let header = viewModel.content.header {
                    Label {
                        headerText(header)
                    } icon: {
                        header.image.image
                    }
                    .font(.footnote.weight(.regular))
                    .foregroundStyle(Color.secondaryLabel)
                    .textCase(nil)
                    .accessibilityRemoveTraits(.isHeader)
                }
            } footer: {
                Text(l("bookmarks.collections.ayahs.delete-hint"))
                    .font(.body)
                    .foregroundStyle(Color.tertiaryLabel)
                    .frame(maxWidth: .infinity)
                    .padding(.top)
                    .textCase(nil)
            }
        }
    }

    @ViewBuilder
    private func headerText(_ header: AyahSetHeader) -> some View {
        if header.helpTopic != nil {
            NoorLinkedText(
                header.text,
                link: NoorTextLink(l("bookmarks.what-changed")) { viewModel.openHeaderHelp() }
            )
        } else {
            Text(header.text)
        }
    }

    private var emptyState: some View {
        NoorListEmptyState(
            title: l("bookmarks.collections.ayahs.no-data.title"),
            text: emptyStateText,
            image: viewModel.content.highlightColor == nil ? .star : .colorSwatch,
            style: .prominent(
                imageColor: viewModel.content.highlightColor?.color ?? Color.accentColor
            )
        )
    }

    private var emptyStateText: String {
        guard let highlightColor = viewModel.content.highlightColor else {
            return l("bookmarks.collections.ayahs.no-data.text")
        }
        return lFormat(
            "bookmarks.collections.ayahs.no-data.colored.text",
            highlightColor.localizedName.lowercased()
        )
    }

    private func ayahRow(_ entry: AyahSetEntry) -> some View {
        let ayah = entry.ayah
        return NoorListItem(
            rightPretitle: quranText(ayah),
            title: "\(ayah: ayah) · \(ayah.page.localizedName)",
            titleColor: .secondaryLabel,
            subtitle: .init(text: .text(entry.date.timeAgo()), location: .trailing),
            action: .sync { viewModel.navigateTo(ayah) }
        )
        .accessibilityHint(l("bookmarks.collections.ayahs.open-hint"))
    }

    private func quranText(_ ayah: AyahNumber) -> MultipartText? {
        guard let text = viewModel.ayahTexts[ayah] else {
            return nil
        }
        return "\(quran: text, font: viewModel.reading.quranFont, lineLimit: 2)"
    }
}
