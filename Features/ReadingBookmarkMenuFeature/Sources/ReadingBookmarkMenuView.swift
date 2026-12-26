import Localization
import NoorUI
import QuranAnnotations
import QuranKit
import SwiftUI
import UIx

@MainActor
struct ReadingBookmarkMenuView: View {
    // MARK: Lifecycle

    init(viewModel: ReadingBookmarkMenuViewModel) {
        _viewModel = StateObject(wrappedValue: viewModel)
    }

    // MARK: Internal

    @StateObject var viewModel: ReadingBookmarkMenuViewModel

    var body: some View {
        ReadingBookmarkMenuContent(
            error: $viewModel.error,
            draftNames: $viewModel.draftNames,
            editMode: viewModel.editModeBinding,
            items: viewModel.items,
            currentPlaces: viewModel.target.currentPlaces,
            isEnabled: !viewModel.isMutating,
            start: { await viewModel.start() },
            saveNames: { await viewModel.saveNames(in: $0) },
            delete: { slot in await delete(slot) },
            select: { slot in await select(slot) }
        )
    }

    // MARK: Private

    @Environment(\.dismiss) private var dismiss
    @Environment(\.showToast) private var showToast

    /// Stays open, so Edit can go on.
    private func delete(_ slot: ReadingBookmarkSlot) async {
        if let toast = await viewModel.delete(slot) {
            showToast?(toast)
        }
    }

    private func select(_ slot: ReadingBookmarkSlot) async {
        guard let toast = await viewModel.select(slot) else {
            return
        }
        showToast?(toast)
        dismiss()
    }
}

@MainActor
struct ReadingBookmarkMenuContent: View {
    @Binding var error: Error?
    @Binding var draftNames: [ReadingBookmarkSlot: String]
    @Binding var editMode: EditMode

    let items: [ReadingBookmarkMenuViewModel.Item]
    let currentPlaces: [ReadingBookmarkPlace]
    let isEnabled: Bool
    let start: AsyncAction
    let saveNames: ([ReadingBookmarkSlot]) async -> Bool
    let delete: AsyncItemAction<ReadingBookmarkSlot>
    let select: AsyncItemAction<ReadingBookmarkSlot>

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric private var headerSpacing = 8.0

    var body: some View {
        PreferredContentSizeMatchesScrollView {
            ScrollView {
                VStack(spacing: 0) {
                    header

                    // The rows are one group: one separator below the header, none between rows.
                    if !items.isEmpty {
                        NoorMenuGroupSeparator()
                    }

                    ForEach(items) { item in
                        ReadingBookmarkMenuRow(
                            item: item,
                            currentPlaces: currentPlaces,
                            name: Binding(
                                get: { draftNames[item.slot] ?? item.name ?? "" },
                                set: { draftNames[item.slot] = $0 }
                            ),
                            isEnabled: isEnabled,
                            editMode: editMode,
                            save: { await saveNames([item.slot]) },
                            delete: { await delete(item.slot) },
                            select: { await select(item.slot) }
                        )
                    }
                }
            }
        }
        .task {
            await start()
        }
        .errorAlert(error: $error)
    }

    /// Puts the Edit button under the title at accessibility sizes, so neither breaks mid-word.
    @ViewBuilder
    private func titleStack(@ViewBuilder content: () -> some View) -> some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, content: content)
        } else {
            HStack(content: content)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: headerSpacing) {
            titleStack {
                Text(l("bookmarks.reading.title"))
                    .font(.headline.bold())
                    .foregroundStyle(Color.label)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityAddTraits(.isHeader)
                EditModeButton(editMode: $editMode)
                    .buttonStyle(.plain)
                    .disabled(items.isEmpty || !isEnabled)
            }
            .font(.subheadline.weight(.semibold))
            Text(l("bookmarks.reading.description"))
                .font(.footnote)
                .foregroundStyle(Color.secondaryLabel)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding()
    }
}

#Preview {
    ReadingBookmarkMenuContent(
        error: .constant(nil),
        draftNames: .constant([:]),
        editMode: .constant(.inactive),
        items: [
            .init(
                slot: .teal,
                name: nil,
                place: .page(Quran.hafsMadani1405.pages[0])
            ),
            .init(
                slot: .orange,
                name: nil,
                place: .ayah(Quran.hafsMadani1405.suras[1].verses[29])
            ),
            .init(
                slot: .red,
                name: nil,
                place: nil
            ),
        ],
        currentPlaces: [.page(Quran.hafsMadani1405.pages[0])],
        isEnabled: true,
        start: {},
        saveNames: { _ in true },
        delete: { _ in },
        select: { _ in }
    )
}

#Preview("Edit") {
    ReadingBookmarkMenuContent(
        error: .constant(nil),
        draftNames: .constant([:]),
        editMode: .constant(.active),
        items: [
            .init(slot: .teal, name: nil, place: .page(Quran.hafsMadani1405.pages[0])),
            .init(slot: .orange, name: "Khatmah", place: nil),
            .init(slot: .red, name: nil, place: nil),
        ],
        currentPlaces: [.page(Quran.hafsMadani1405.pages[0])],
        isEnabled: true,
        start: {},
        saveNames: { _ in true },
        delete: { _ in },
        select: { _ in }
    )
}
