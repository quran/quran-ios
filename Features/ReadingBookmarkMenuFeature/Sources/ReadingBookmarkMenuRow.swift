#if QURAN_SYNC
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
    /// The Remove button's tap target, taller than its capsule.
    @ScaledMetric private var minimumTapHeight = 44.0

    var action: Action {
        Action(item.placement, currentPlacements: currentPlacements)
    }

    /// VoiceOver's name for the action, naming the bookmark, like "Remove Teal".
    var actionAccessibilityLabel: String {
        action.title(for: item, naming: .distinct)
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

    /// The bookmark that's here offers only its Remove button, so tapping the row can't remove it unawares.
    @ViewBuilder private var bookmarkRow: some View {
        if action == .remove {
            rowContent {
                AsyncButton {
                    await select()
                } label: {
                    actionLabel
                        .frame(minHeight: minimumTapHeight)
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
        // VoiceOver reads the name and where it is in one stop, before the row's Remove button.
        .accessibilityElement(children: .combine)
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
                capsule(foreground: Color.systemRed, background: Color.systemRed.opacity(0.15))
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
    /// The action alone, beside the bookmark's name in its row.
    var shortTitle: String {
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
