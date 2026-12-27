import FeaturesSupport
import Localization
import NoorUI
import QuranAnnotations
import QuranKit
import SwiftUI
import UIx

@MainActor
struct ReadingBookmarkMenuRow: View {
    typealias Action = ReadingBookmarkTargetAction

    enum ActionStyle {
        case prominent
        case plain
    }

    let item: ReadingBookmarkMenuViewModel.Item
    /// The places that count as "here", like both pages of an iPad spread.
    let currentPlaces: [ReadingBookmarkPlace]
    @Binding var name: String
    let isEnabled: Bool
    let editMode: EditMode
    /// Keeps the icon and name in line with rows that can be deleted, when this one can't.
    var reservesDeleteSpace = false
    let save: () async -> Bool
    let delete: AsyncAction
    let select: AsyncAction

    @FocusState private var isNameFocused: Bool
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    @ScaledMetric private var verticalPadding = 12.0
    @ScaledMetric private var actionHorizontalPadding = 12.0
    @ScaledMetric private var actionVerticalPadding = 6.0
    /// The Clear and delete buttons' tap targets, larger than what they draw.
    @ScaledMetric private var minimumTapLength = 44.0

    var action: Action {
        Action(item.place, currentPlaces: currentPlaces)
    }

    /// VoiceOver's name for the action, naming the bookmark, like "Clear Teal".
    var actionAccessibilityLabel: String {
        action.title(for: item)
    }

    var actionStyle: ActionStyle {
        switch action {
        case .moveHere:
            .prominent
        case .setHere, .clear:
            .plain
        }
    }

    var deleteAccessibilityLabel: String {
        l("button.delete") + l("list.separator.comma") + item.displayName
    }

    var subtitle: MultipartText {
        switch action {
        case .clear:
            return .text(l("bookmarks.reading.saved-here"))
        case .setHere:
            return .text(l("bookmarks.reading.not-placed"))
        case .moveHere:
            switch item.place {
            case .ayah(let ayah):
                return .localizedFormat("bookmarks.reading.location", "\(ayah: ayah, nameStyle: .text)")
            case .page(let page):
                return .localizedFormat("bookmarks.reading.location", "\(page: page, nameStyle: .text)")
            case nil:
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

    private var editingRow: some View {
        HStack {
            if item.canDelete {
                deleteButton
            } else if reservesDeleteSpace {
                deleteButton
                    .hidden()
            }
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

    private var deleteButton: some View {
        AsyncButton {
            await delete()
        } label: {
            NoorSystemImage.deleteRow.image
                .foregroundStyle(Color.systemRed)
                .opacity(isEnabled ? 1 : 0.4)
                .frame(minWidth: minimumTapLength, minHeight: minimumTapLength)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        // Keeps the larger target from growing the row or indenting the symbol.
        .padding(.vertical, -verticalPadding)
        .padding(.horizontal, -verticalPadding)
        .accessibilityLabel(deleteAccessibilityLabel)
    }

    /// The bookmark that's here offers only its Clear button, so tapping the row can't clear it unawares.
    @ViewBuilder private var bookmarkRow: some View {
        if action == .clear {
            rowContent {
                AsyncButton {
                    await select()
                } label: {
                    actionLabel
                        .frame(minHeight: minimumTapLength)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(actionAccessibilityLabel)
            }
        } else {
            AsyncButton {
                await select()
            } label: {
                rowContent { actionLabel }
                    .contentShape(Rectangle())
            }
            .buttonStyle(BackgroundHighlightingStyle())
        }
    }

    private func rowContent(@ViewBuilder action: () -> some View) -> some View {
        Group {
            if dynamicTypeSize >= .xxLarge {
                // The action gets the row's full width under the labels, so neither breaks mid-word.
                VStack(alignment: .leading) {
                    HStack {
                        icon
                        labels
                        Spacer(minLength: 0)
                    }
                    action()
                        .fixedSize(horizontal: false, vertical: true)
                        .opacity(isEnabled ? 1 : 0.4)
                }
            } else {
                HStack {
                    icon
                    labels
                    Spacer(minLength: 0)
                    action()
                        .fixedSize()
                        .opacity(isEnabled ? 1 : 0.4)
                }
            }
        }
        .padding(.horizontal)
        .padding(.vertical, verticalPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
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
        // VoiceOver reads the name and where it is in one stop, before the row's Clear button.
        .accessibilityElement(children: .combine)
    }

    private var icon: some View {
        ReadingBookmarkIcon(style: item.place == nil ? .outline : .filled)
            .foregroundColor(isEnabled ? item.slot.swiftUIColor : .tertiaryLabel)
            .accessibilityHidden(true)
    }

    private var actionLabel: some View {
        Group {
            switch actionStyle {
            case .prominent:
                capsule(foreground: Color.onAccent, background: Color.accentColor)
            case .plain:
                capsule(foreground: Color.accentColor, background: .clear)
            }
        }
        .font(.footnote.bold())
    }

    private func capsule(foreground: Color, background: Color) -> some View {
        Text(action.shortTitle)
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
            place: .page(Quran.hafsMadani1405.pages[0])
        ),
        currentPlaces: [.page(Quran.hafsMadani1405.pages[0])],
        name: .constant(""),
        isEnabled: true,
        editMode: .active,
        save: { true },
        delete: {},
        select: {}
    )
}
