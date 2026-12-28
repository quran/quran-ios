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
                ReadingBookmarkMenuContent(
                    viewModel: viewModel,
                    delete: { slot in await delete(slot) },
                    select: { slot in await select(slot) }
                )
            }
        }
        .task {
            await viewModel.start()
        }
        .onDisappear {
            Task { await viewModel.saveNamesOnClose() }
        }
        .errorAlert(error: $viewModel.error)
    }

    /// The size that shows the whole list, known before it's on screen.
    static func contentSize(for viewModel: ReadingBookmarkMenuViewModel) -> CGSize {
        let content = ReadingBookmarkMenuContent(viewModel: viewModel, delete: { _ in }, select: { _ in })
        return UIHostingController(rootView: content)
            .sizeThatFits(in: CGSize(width: 320, height: CGFloat.greatestFiniteMagnitude))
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
    @Binding var draftNames: [ReadingBookmarkSlot: String]
    @Binding var editMode: EditMode

    let items: [ReadingBookmarkMenuViewModel.Item]
    let currentPlaces: [ReadingBookmarkPlace]
    let isEnabled: Bool
    let showsAdd: Bool
    let add: @MainActor () -> Void
    let saveNames: ([ReadingBookmarkSlot]) async -> Bool
    let delete: AsyncItemAction<ReadingBookmarkSlot>
    let select: AsyncItemAction<ReadingBookmarkSlot>

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric private var headerSpacing = 8.0
    @ScaledMetric private var addVerticalPadding = 12.0
    @ScaledMetric private var iconLength = 24.0

    /// Extends the Edit button's tap target past its text, to 44 points, without moving the text.
    private let editTapInset = 15.0

    private var canEdit: Bool {
        !items.isEmpty && isEnabled
    }

    var body: some View {
        VStack(spacing: 0) {
            header

            // The bookmarks are one group: one separator below the header, none between them.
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
                    reservesDeleteSpace: items.contains(where: \.canDelete),
                    save: { await saveNames([item.slot]) },
                    delete: { await delete(item.slot) },
                    select: { await select(item.slot) }
                )
            }

            if showsAdd {
                NoorMenuGroupSeparator(insetsHorizontally: false)
                addRow
            }
        }
    }

    private var addRow: some View {
        Button(action: add) {
            HStack {
                // Lines up with the bookmarks' ribbons.
                NoorSystemImage.plusCircle.image
                    .frame(width: iconLength, height: iconLength)
                    .accessibilityHidden(true)
                Text(l("bookmarks.reading.new"))
                    .multilineTextAlignment(.leading)
            }
            .foregroundStyle(Color.accentColor)
            .padding(.horizontal)
            .padding(.vertical, addVerticalPadding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(BackgroundHighlightingStyle())
        .disabled(!isEnabled)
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
                    .buttonStyle(CustomButtonStyle { button in
                        button.label
                            .opacity(button.isPressed || !canEdit ? 0.4 : 1)
                            .padding(editTapInset)
                            .contentShape(Rectangle())
                    })
                    .padding(-editTapInset)
                    .disabled(!canEdit)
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

extension ReadingBookmarkMenuContent {
    init(
        viewModel: ReadingBookmarkMenuViewModel,
        delete: @escaping AsyncItemAction<ReadingBookmarkSlot>,
        select: @escaping AsyncItemAction<ReadingBookmarkSlot>
    ) {
        self.init(
            draftNames: Binding(get: { viewModel.draftNames }, set: { viewModel.draftNames = $0 }),
            editMode: viewModel.editModeBinding,
            items: viewModel.items,
            currentPlaces: viewModel.target.currentPlaces,
            isEnabled: !viewModel.isMutating,
            showsAdd: viewModel.showsAdd,
            add: { viewModel.add() },
            saveNames: { await viewModel.saveNames(in: $0) },
            delete: delete,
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
        showsAdd: true,
        add: {},
        saveNames: { _ in true },
        delete: { _ in },
        select: { _ in }
    )
}

#Preview("Edit") {
    ReadingBookmarkMenuContent(
        draftNames: .constant([:]),
        editMode: .constant(.active),
        items: [
            .init(slot: .teal, name: nil, place: .page(Quran.hafsMadani1405.pages[0])),
            .init(slot: .orange, name: "Khatmah", place: nil),
            .init(slot: .red, name: nil, place: nil),
        ],
        currentPlaces: [.page(Quran.hafsMadani1405.pages[0])],
        isEnabled: true,
        showsAdd: false,
        add: {},
        saveNames: { _ in true },
        delete: { _ in },
        select: { _ in }
    )
}
