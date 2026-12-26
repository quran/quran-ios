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
        PreferredContentSizeMatchesScrollView {
            ScrollView {
                ReadingBookmarkMenuContent(viewModel: viewModel, select: { slot in await select(slot) })
            }
        }
        .task {
            await viewModel.start()
        }
        .errorAlert(error: $viewModel.error)
    }

    /// The size that shows the whole list, known before it's on screen.
    static func contentSize(for viewModel: ReadingBookmarkMenuViewModel) -> CGSize {
        UIHostingController(rootView: ReadingBookmarkMenuContent(viewModel: viewModel, select: { _ in }))
            .sizeThatFits(in: CGSize(width: 320, height: CGFloat.greatestFiniteMagnitude))
    }

    // MARK: Private

    @Environment(\.dismiss) private var dismiss
    @Environment(\.showToast) private var showToast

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
    @Binding var draftNames: [ReadingBookmarkSlot: String]
    @Binding var editMode: EditMode

    let items: [ReadingBookmarkMenuViewModel.Item]
    let currentPlacements: [PlacedReadingBookmark.Placement]
    let isFirstRun: Bool
    let isEnabled: Bool
    let saveNames: ([ReadingBookmarkSlot]) async -> Bool
    let select: AsyncItemAction<ReadingBookmarkSlot>

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric private var headerSpacing = 8.0

    var body: some View {
        VStack(spacing: 0) {
            header

            // The rows are one group: one separator below the header, none between rows.
            if !items.isEmpty {
                NoorMenuGroupSeparator()
            }

            ForEach(items) { item in
                ReadingBookmarkMenuRow(
                    item: item,
                    currentPlacements: currentPlacements,
                    isFirstRun: isFirstRun,
                    name: Binding(
                        get: { draftNames[item.slot] ?? item.name ?? "" },
                        set: { draftNames[item.slot] = $0 }
                    ),
                    isEnabled: isEnabled,
                    editMode: editMode,
                    save: { await saveNames([item.slot]) },
                    select: { await select(item.slot) }
                )
            }
        }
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
                if !isFirstRun {
                    EditModeButton(editMode: $editMode)
                        .buttonStyle(.plain)
                        .disabled(items.isEmpty || !isEnabled)
                }
            }
            .font(.subheadline.weight(.semibold))
            // Waits for the bookmarks so the explanation doesn't switch to the first-run copy after it appears.
            if !items.isEmpty {
                if isFirstRun {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(l("bookmarks.reading.first-run.title"))
                            .font(.subheadline.bold())
                            .foregroundStyle(Color.label)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityAddTraits(.isHeader)
                        description(l("bookmarks.reading.description"))
                    }
                } else {
                    description(l("bookmarks.reading.description"))
                }
            }
        }
        .padding()
    }

    private func description(_ text: String) -> some View {
        Text(text)
            .font(.footnote)
            .foregroundStyle(Color.secondaryLabel)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
    }
}

extension ReadingBookmarkMenuContent {
    init(viewModel: ReadingBookmarkMenuViewModel, select: @escaping AsyncItemAction<ReadingBookmarkSlot>) {
        self.init(
            draftNames: Binding(get: { viewModel.draftNames }, set: { viewModel.draftNames = $0 }),
            editMode: viewModel.editModeBinding,
            items: viewModel.items,
            currentPlacements: viewModel.target.currentPlacements,
            isFirstRun: viewModel.isFirstRun,
            isEnabled: !viewModel.isMutating,
            saveNames: { await viewModel.saveNames(in: $0) },
            select: select
        )
    }
}

#Preview {
    ReadingBookmarkMenuContent(
        draftNames: .constant([:]),
        editMode: .constant(.inactive),
        items: [
            .init(
                slot: .teal,
                name: nil,
                placement: .page(Quran.hafsMadani1405.pages[0])
            ),
            .init(
                slot: .orange,
                name: nil,
                placement: .ayah(Quran.hafsMadani1405.suras[1].verses[29])
            ),
            .init(
                slot: .red,
                name: nil,
                placement: .unplaced
            ),
        ],
        currentPlacements: [.page(Quran.hafsMadani1405.pages[0])],
        isFirstRun: false,
        isEnabled: true,
        saveNames: { _ in true },
        select: { _ in }
    )
}

#Preview("First run") {
    ReadingBookmarkMenuContent(
        draftNames: .constant([:]),
        editMode: .constant(.inactive),
        items: ReadingBookmarkSlot.allCases.map { .init(slot: $0, name: nil, placement: .unplaced) },
        currentPlacements: [.page(Quran.hafsMadani1405.pages[0])],
        isFirstRun: true,
        isEnabled: true,
        saveNames: { _ in true },
        select: { _ in }
    )
}
