//
//  DropdownButton.swift
//  QuranEngine
//
//  Created by Mohamed Afifi on 2025-03-28.
//

import SwiftUI
import UIx

public struct DropdownButton<Item: Hashable, Content: View>: View {
    private let title: String
    private let items: [Item]
    @Binding private var selectedItem: Item
    private let value: String
    private let content: (Item) -> Content

    @ScaledMetric private var horizontalPadding = 12.0
    @ScaledMetric private var verticalPadding = 6.0
    @ScaledMetric private var cornerRadius = Dimensions.cornerRadius

    /// - Parameters:
    ///   - title: What the menu chooses, which only VoiceOver reads.
    ///   - value: The selected item as text, for VoiceOver.
    public init(
        title: String,
        items: [Item],
        selectedItem: Binding<Item>,
        value: String,
        @ViewBuilder content: @escaping (Item) -> Content
    ) {
        self.title = title
        self.items = items
        _selectedItem = selectedItem
        self.value = value
        self.content = content
    }

    public var body: some View {
        // The outlined button sizes the row, and the menu over it reaches past it for its touch target.
        outlinedButton
            .hidden()
            .overlay { menu }
    }

    private var menu: some View {
        // Capture only the content closure, as SegmentedChoicesPicker does.
        let itemContent = content

        return Menu {
            Picker(title, selection: $selectedItem) {
                ForEach(items, id: \.self) { item in
                    itemContent(item).tag(item)
                }
            }
            .pickerStyle(.inline)
            .labelsHidden()
        } label: {
            outlinedButton
                .minimumTouchTarget()
        }
        .accessibilityLabel(title)
        .accessibilityValue(value)
        // Voice Control matches these, and only the value is on screen.
        .accessibilityInputLabels([value, title])
    }

    private var outlinedButton: some View {
        HStack {
            content(selectedItem)
            NoorSystemImage.expand.image
                .font(.caption)
        }
        .padding(.horizontal, horizontalPadding)
        .padding(.vertical, verticalPadding)
        .background(
            RoundedRectangle(cornerRadius: cornerRadius)
                .stroke(Color.systemGray)
        )
        .foregroundStyle(Color.label)
    }
}
