#if QURAN_SYNC
import Localization
import NoorUI
import QuranAnnotations
import QuranKit
import SwiftUI
import UIx

@MainActor
struct ReadingBookmarkMenuRow: View {
    enum Action {
        case remove
        case moveHere
        case setHere
    }

    enum ActionStyle {
        case destructive
        case prominent
        case plain
    }

    let item: ReadingBookmarkMenuViewModel.Item
    /// The placements that count as "here", like both pages of an iPad spread.
    let currentPlacements: [PlacedReadingBookmark.Placement]
    let isFirstRun: Bool
    @Binding var name: String
    let isEnabled: Bool
    let editMode: EditMode
    let save: () async -> Bool
    let select: AsyncAction

    @FocusState private var isNameFocused: Bool
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    @ScaledMetric private var verticalPadding = 12.0
    @ScaledMetric private var actionHorizontalPadding = 12.0
    @ScaledMetric private var actionVerticalPadding = 6.0

    var action: Action {
        switch item.placement {
        case .unplaced:
            .setHere
        case .ayah(let ayah):
            currentPlacements.contains(.ayah(ayah)) ? .remove : .moveHere
        case .page(let page):
            currentPlacements.contains(.page(page)) ? .remove : .moveHere
        }
    }

    var actionStyle: ActionStyle {
        switch action {
        case .remove:
            .destructive
        case .moveHere:
            .prominent
        case .setHere:
            // Only the first run's suggested slot fills its Set here, so it reads as the default choice.
            isFirstRun && isSuggested ? .prominent : .plain
        }
    }

    var subtitle: MultipartText {
        switch action {
        case .remove:
            return .text(l("bookmarks.reading.saved-here"))
        case .setHere:
            return .text(l(isSuggested ? "bookmarks.reading.first-run.suggested" : "bookmarks.reading.not-placed"))
        case .moveHere:
            switch item.placement {
            case .ayah(let ayah):
                return .localizedFormat("bookmarks.reading.location", "\(ayah: ayah, nameStyle: .text)")
            case .page(let page):
                return .localizedFormat("bookmarks.reading.location", "\(page: page, nameStyle: .text)")
            case .unplaced:
                return .text(l("bookmarks.reading.not-placed"))
            }
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            if editMode.isEditing {
                editingRow
            } else {
                bookmarkRow
            }
        }
        .disabled(!isEnabled)
    }

    private var isSuggested: Bool {
        isFirstRun && item.slot == .teal
    }

    private var editingRow: some View {
        HStack {
            icon
            TextField(item.slot.displayName, text: $name)
                .focused($isNameFocused)
                .textFieldStyle(.roundedBorder)
                .textInputAutocapitalization(.words)
                .disableAutocorrection(true)
                .submitLabel(.done)
                .onSubmit {
                    Task { @MainActor in
                        if await save() {
                            isNameFocused = false
                        }
                    }
                }
                .accessibilityLabel(lFormat("bookmarks.reading.name.accessibility-label", item.slot.displayName))
        }
        .padding(.horizontal)
        .padding(.vertical, verticalPadding)
    }

    private var bookmarkRow: some View {
        AsyncButton {
            await select()
        } label: {
            Group {
                if dynamicTypeSize >= .xxLarge {
                    // The action gets the row's full width under the labels, so neither breaks mid-word.
                    VStack(alignment: .leading) {
                        HStack {
                            icon
                            labels
                            Spacer(minLength: 0)
                        }
                        actionLabel
                            .fixedSize(horizontal: false, vertical: true)
                            .opacity(isEnabled ? 1 : 0.4)
                    }
                } else {
                    HStack {
                        icon
                        labels
                        Spacer(minLength: 0)
                        actionLabel
                            .fixedSize()
                            .opacity(isEnabled ? 1 : 0.4)
                    }
                }
            }
            .padding(.horizontal)
            .padding(.vertical, verticalPadding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(BackgroundHighlightingStyle())
    }

    private var labels: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(item.displayName)
                .fontWeight(.semibold)
                .foregroundColor(isEnabled ? .label : .tertiaryLabel)
            subtitle.view(ofSize: .footnote, alignment: .topLeading, wrapsWideReferences: true)
                .foregroundColor(isEnabled ? .secondaryLabel : .tertiaryLabel)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var icon: some View {
        ReadingBookmarkIcon(style: item.placement == .unplaced ? .outline : .filled)
            .foregroundColor(isEnabled ? item.slot.swiftUIColor : .tertiaryLabel)
            .accessibilityHidden(true)
    }

    private var actionLabel: some View {
        Group {
            switch actionStyle {
            case .destructive:
                Text(action.title)
                    .foregroundStyle(Color.systemRed)
            case .prominent:
                capsule(foreground: Color.onAccent, background: Color.accentColor)
            case .plain:
                capsule(foreground: Color.accentColor, background: .clear)
            }
        }
        .font(.footnote.bold())
    }

    private func capsule(foreground: Color, background: Color) -> some View {
        Text(action.title)
            .foregroundStyle(foreground)
            .padding(.horizontal, actionHorizontalPadding)
            .padding(.vertical, actionVerticalPadding)
            .background(background, in: Capsule())
    }
}

#Preview {
    ReadingBookmarkMenuRow(
        item: .init(
            slot: .teal,
            name: nil,
            placement: .page(Quran.hafsMadani1405.pages[0])
        ),
        currentPlacements: [.page(Quran.hafsMadani1405.pages[0])],
        isFirstRun: false,
        name: .constant(""),
        isEnabled: true,
        editMode: .active,
        save: { true },
        select: {}
    )
}

private extension ReadingBookmarkMenuRow.Action {
    var title: String {
        switch self {
        case .remove:
            l("button.remove")
        case .moveHere:
            l("bookmarks.reading.move-here")
        case .setHere:
            l("bookmarks.reading.set-here")
        }
    }
}
#endif
