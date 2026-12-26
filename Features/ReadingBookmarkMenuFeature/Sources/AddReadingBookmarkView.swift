//
//  AddReadingBookmarkView.swift
//

import Localization
import NoorUI
import QuranAnnotations
import SwiftUI
import UIx

/// The small sheet that names a new reading bookmark, whose color is already chosen.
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
                nextSlot: viewModel.nextSlot,
                suggestedNames: viewModel.suggestedNames,
                isSelected: { viewModel.isSelected($0) },
                addsHere: viewModel.place != nil,
                canAdd: viewModel.canAdd,
                switchColor: { viewModel.switchColor() },
                add: { await viewModel.add() }
            )
            .background(
                GeometryReader { geometry in
                    Color.clear.preference(key: ContentHeightKey.self, value: geometry.size.height)
                }
            )
        }
        .onPreferenceChange(ContentHeightKey.self) { height in
            // Called on the main thread, outside a transaction that could be laying out the sheet.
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
    let nextSlot: ReadingBookmarkSlot?
    let suggestedNames: [String]
    let isSelected: (String) -> Bool
    /// Whether the new bookmark is placed too, not only created.
    let addsHere: Bool
    let canAdd: Bool
    let switchColor: () -> Void
    let add: AsyncAction

    var body: some View {
        VStack(alignment: .leading, spacing: spacing) {
            nameField
            if !suggestedNames.isEmpty {
                suggestions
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
        if let nextSlot {
            Button(action: switchColor) {
                HStack(spacing: 2) {
                    ribbonIcon
                    NoorSystemImage.switchColor.image
                        .font(.caption)
                        .foregroundStyle(Color.secondaryLabel)
                }
                .minimumTouchTarget()
                .padding(.horizontal, fieldInset)
                .background(
                    Color.tertiarySystemBackground,
                    in: RoundedRectangle(cornerRadius: fieldCornerRadius - fieldInset, style: .continuous)
                )
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(l("bookmarks.reading.new.color"))
            .accessibilityValue(slot.displayName)
            .accessibilityHint(lFormat("bookmarks.reading.new.color.hint", nextSlot.displayName))
        } else {
            ribbonIcon
                .frame(minWidth: 44, minHeight: 44)
                .accessibilityElement()
                .accessibilityLabel(l("bookmarks.reading.new.color"))
                .accessibilityValue(slot.displayName)
        }
    }

    private var ribbonIcon: some View {
        ReadingBookmarkIcon(style: .filled)
            .foregroundColor(slot.swiftUIColor)
    }

    @ViewBuilder private var suggestions: some View {
        if #available(iOS 16.0, *) {
            WrappingHStack(alignment: .leading, horizontalSpacing: chipSpacing, verticalSpacing: chipSpacing) {
                chips
            }
        } else {
            VStack(alignment: .leading, spacing: chipSpacing) {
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
                    .contentShape(Capsule())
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
        nextSlot: .orange,
        suggestedNames: ["Memorization", "Khatmah", "Review", "Listening", "Tafsir"],
        isSelected: { $0 == "Khatmah" },
        addsHere: true,
        canAdd: true,
        switchColor: {},
        add: {}
    )
}

#Preview("One color left") {
    AddReadingBookmarkContent(
        name: .constant(""),
        slot: .orange,
        nextSlot: nil,
        suggestedNames: ["Khatmah", "Review", "Listening", "Tafsir"],
        isSelected: { _ in false },
        addsHere: false,
        canAdd: false,
        switchColor: {},
        add: {}
    )
}
