//
//  AddReadingBookmarkView.swift
//

import Localization
import NoorUI
import QuranAnnotations
import SwiftUI
import UIx

@MainActor
struct AddReadingBookmarkView: View {
    // MARK: Internal

    @ObservedObject var viewModel: AddReadingBookmarkViewModel
    let contentHeightChanged: (CGFloat) -> Void

    var body: some View {
        ScrollView {
            AddReadingBookmarkContent(
                name: $viewModel.name,
                slot: viewModel.slot,
                freeSlots: viewModel.freeSlots,
                suggestedNames: viewModel.suggestedNames,
                isSelected: { viewModel.isSelected($0) },
                addsHere: viewModel.place != nil,
                canAdd: viewModel.canAdd,
                selectSlot: { viewModel.select($0) },
                add: { await viewModel.add() }
            )
            .background(
                GeometryReader { geometry in
                    Color.clear.preference(key: ContentHeightKey.self, value: geometry.size.height)
                }
            )
        }
        .onPreferenceChange(ContentHeightKey.self) { height in
            // Async, since this can run while the sheet is laid out.
            DispatchQueue.main.async { contentHeightChanged(height) }
        }
        .task { await viewModel.start() }
        .errorAlert(error: $viewModel.error)
    }
}

private struct ContentHeightKey: PreferenceKey {
    static let defaultValue: CGFloat = 0

    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

@MainActor
private struct AddReadingBookmarkContent: View {
    // MARK: Internal

    @Binding var name: String
    let slot: ReadingBookmarkSlot
    let freeSlots: [ReadingBookmarkSlot]
    let suggestedNames: [String]
    let isSelected: (String) -> Bool
    let addsHere: Bool
    let canAdd: Bool
    let selectSlot: (ReadingBookmarkSlot) -> Void
    let add: AsyncAction

    var body: some View {
        VStack(alignment: .leading, spacing: spacing) {
            nameField
            if !suggestedNames.isEmpty {
                suggestions
                    // The chips' tap targets reach into the spacing around them.
                    .padding(.vertical, -chipSpacing / 2)
            }
            ProminentRoundedButton(
                label: l(addsHere ? "bookmarks.reading.new.add-here" : "bookmarks.reading.new.add"),
                isCapsule: true,
                // A second tap would cancel a save that may already be stored.
                tapPolicy: .ignoreWhileRunning,
                action: add
            )
            .disabled(!canAdd)
        }
        .padding()
    }

    // MARK: Private

    @FocusState private var isNameFocused: Bool
    @ScaledMetric private var spacing = 16.0
    @ScaledMetric private var chipSpacing = 8.0
    @ScaledMetric private var chipHorizontalPadding = 14.0
    @ScaledMetric private var chipVerticalPadding = 8.0
    @ScaledMetric private var fieldInset = 6.0
    @ScaledMetric private var dividerHeight = 24.0
    @ScaledMetric private var fieldCornerRadius = Dimensions.cornerRadius

    private var nameField: some View {
        HStack {
            ribbon
            TextField(l("bookmarks.reading.new.name"), text: $name)
                .focused($isNameFocused)
                .submitLabel(.done)
                .frame(maxHeight: .infinity)
        }
        .padding(fieldInset)
        .fixedSize(horizontal: false, vertical: true)
        .background(Color.tertiarySystemFill, in: RoundedRectangle(cornerRadius: fieldCornerRadius, style: .continuous))
        .contentShape(Rectangle())
        .onTapGesture { isNameFocused = true }
    }

    @ViewBuilder private var ribbon: some View {
        if freeSlots.count > 1 {
            HStack(spacing: fieldInset) {
                colorMenu
                // A divider is too faint on the field's fill.
                Color.tertiaryLabel
                    .frame(width: 1, height: dividerHeight)
            }
        } else {
            ribbonIcon
                .minimumTouchTarget()
                .accessibilityElement()
                .accessibilityLabel(l("bookmarks.reading.new.color"))
                .accessibilityValue(slot.displayName)
        }
    }

    private var colorMenu: some View {
        Menu {
            ForEach(freeSlots, id: \.self) { freeSlot in
                Toggle(isOn: Binding(get: { freeSlot == slot }, set: { _ in selectSlot(freeSlot) })) {
                    Label {
                        Text(freeSlot.displayName)
                    } icon: {
                        menuIcon(freeSlot)
                    }
                }
            }
        } label: {
            HStack(spacing: 2) {
                ribbonIcon
                NoorSystemImage.popUpMenu.image
                    .font(.footnote)
                    .foregroundStyle(Color.secondaryLabel)
            }
            .minimumTouchTarget()
            .padding(.horizontal, fieldInset)
            .contentShape(Rectangle())
        }
        .accessibilityLabel(l("bookmarks.reading.new.color"))
        .accessibilityValue(slot.displayName)
    }

    /// Menus draw symbols in one color unless the image carries its own.
    @ViewBuilder
    private func menuIcon(_ slot: ReadingBookmarkSlot) -> some View {
        if let image = NoorSystemImage.bookmark.uiImage?.withTintColor(slot.color, renderingMode: .alwaysOriginal) {
            Image(uiImage: image)
        }
    }

    private var ribbonIcon: some View {
        ReadingBookmarkIcon(style: .filled)
            .foregroundColor(slot.swiftUIColor)
    }

    @ViewBuilder private var suggestions: some View {
        if #available(iOS 16.0, *) {
            WrappingHStack(alignment: .leading, horizontalSpacing: chipSpacing, verticalSpacing: 0) {
                chips
            }
        } else {
            VStack(alignment: .leading, spacing: 0) {
                chips
            }
        }
    }

    private var chips: some View {
        ForEach(suggestedNames, id: \.self) { suggestedName in
            let isSelected = isSelected(suggestedName)
            Button {
                name = suggestedName
            } label: {
                Text(suggestedName)
                    .font(.subheadline)
                    .foregroundStyle(isSelected ? Color.onAccent : Color.label)
                    .padding(.horizontal, chipHorizontalPadding)
                    .padding(.vertical, chipVerticalPadding)
                    .background(isSelected ? Color.accentColor : Color.tertiarySystemFill, in: Capsule())
                    // The space between the lines of chips takes taps too.
                    .padding(.vertical, chipSpacing / 2)
                    .minimumTouchTarget()
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(isSelected ? .isSelected : [])
        }
    }
}

#Preview("Two colors left") {
    AddReadingBookmarkContent(
        name: .constant("Khatmah"),
        slot: .red,
        freeSlots: [.red, .orange],
        suggestedNames: ["Memorization", "Khatmah", "Review", "Listening", "Tafsir"],
        isSelected: { $0 == "Khatmah" },
        addsHere: true,
        canAdd: true,
        selectSlot: { _ in },
        add: {}
    )
}

#Preview("One color left") {
    AddReadingBookmarkContent(
        name: .constant(""),
        slot: .orange,
        freeSlots: [.orange],
        suggestedNames: ["Khatmah", "Review", "Listening", "Tafsir"],
        isSelected: { _ in false },
        addsHere: false,
        canAdd: false,
        selectSlot: { _ in },
        add: {}
    )
}
