//
//  NoorSection.swift
//
//
//  Created by Mohamed Afifi on 2023-07-04.
//

import Localization
import SwiftUI
import UIx

public struct NoorBasicSection<Content: View>: View {
    // MARK: Lifecycle

    /// - Parameters:
    ///   - descriptionLink: Ends the description with a link, such as "Learn more".
    ///   - footerLink: Ends the footer with a link.
    public init(
        title: String? = nil,
        description: String? = nil,
        descriptionLink: NoorTextLink? = nil,
        footer: String? = nil,
        footerLink: NoorTextLink? = nil,
        isExpanded: Binding<Bool>? = nil,
        @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self.description = description
        self.descriptionLink = descriptionLink
        self.footer = footer
        self.footerLink = footerLink
        self.isExpanded = isExpanded
        self.content = content()
    }

    // MARK: Public

    public var body: some View {
        if let isExpanded, #available(iOS 17.0, *) {
            if let footer {
                // `Section(isExpanded:)` has no footer, so collapse the rows by hand.
                Section {
                    if isExpanded.wrappedValue {
                        content
                    }
                } header: {
                    collapsibleHeader(isExpanded: isExpanded)
                } footer: {
                    footerLine(footer)
                }
            } else {
                Section(isExpanded: isExpanded) {
                    content
                } header: {
                    collapsibleHeader(isExpanded: isExpanded)
                }
            }
        } else if let footer {
            if let title {
                Section {
                    content
                } header: {
                    header(title)
                } footer: {
                    footerLine(footer)
                }
            } else {
                Section {
                    content
                } footer: {
                    footerLine(footer)
                }
            }
        } else if let title {
            Section {
                content
            } header: {
                header(title)
            }
        } else {
            Section {
                content
            }
        }
    }

    // MARK: Internal

    let title: String?
    /// A line under the title that says what the section is for.
    let description: String?
    let descriptionLink: NoorTextLink?
    let footer: String?
    let footerLink: NoorTextLink?
    let isExpanded: Binding<Bool>?
    let content: Content

    // MARK: Private

    /// The List adds about this much margin around the header label, outside the Button.
    /// Expanding only the content shape covers that margin without changing the layout.
    private let headerHitSlop: CGFloat = 10

    @ViewBuilder
    private func footerLine(_ footer: String) -> some View {
        if let footerLink {
            NoorLinkedText(footer, link: footerLink)
        } else {
            Text(footer)
        }
    }

    @ViewBuilder
    private func header(_ title: String) -> some View {
        if let description {
            VStack(alignment: .leading) {
                Text(title)
                descriptionLine(description)
                    .font(.footnote.weight(.regular))
                    .foregroundStyle(Color.secondaryLabel)
                    .textCase(nil)
                    // Only the title is a heading.
                    .accessibilityRemoveTraits(.isHeader)
            }
        } else {
            Text(title)
        }
    }

    /// A collapsible header is one button already, so there the description shows without its link.
    @ViewBuilder
    private func descriptionLine(_ description: String) -> some View {
        if let descriptionLink, isExpanded == nil {
            NoorLinkedText(description, link: descriptionLink)
        } else {
            Text(description)
        }
    }

    @ViewBuilder
    private func collapsibleHeader(isExpanded: Binding<Bool>) -> some View {
        Button {
            withAnimation(NoorAnimation.standard) {
                isExpanded.wrappedValue.toggle()
            }
        } label: {
            HStack {
                if let title {
                    header(title)
                }
                Spacer()
                NoorSystemImage.expand.image
                    .font(.footnote.weight(.semibold))
                    .rotationEffect(.degrees(isExpanded.wrappedValue ? 0 : -90))
            }
            .contentShape(Rectangle().inset(by: -headerHitSlop))
        }
        .buttonStyle(.plain)
        // The label replaces the content, so it carries the description too.
        .accessibilityLabel([title, description].compactMap { $0 }.joined(separator: ", "))
        .accessibilityHint(l(isExpanded.wrappedValue ? "accessibility.section.collapse" : "accessibility.section.expand"))
    }
}

public struct SelfIdentifiable<T: Hashable>: Identifiable {
    // MARK: Lifecycle

    public init(value: T) {
        self.value = value
    }

    // MARK: Public

    public let value: T

    public var id: T { value }
}

public struct NoorListRows<Item: Identifiable, Row: View>: View {
    // MARK: Lifecycle

    public init(
        _ items: [Item],
        canDelete: @escaping @MainActor @Sendable (Item) -> Bool = { _ in true },
        onDelete: ItemDeletionAction<Item>? = nil,
        onMove: ((IndexSet, Int) -> Void)? = nil,
        @ViewBuilder row: @escaping (Item) -> Row
    ) {
        self.items = items
        self.canDelete = canDelete
        self.onDelete = onDelete
        self.onMove = onMove
        self.row = row
    }

    // MARK: Public

    public var body: some View {
        ForEach(items) { item in
            NoorDeletableRow(
                content: row(item),
                isDeleteEnabled: onDelete != nil && canDelete(item) && !deletingItemIDs.contains(item.id),
                delete: { delete(item) }
            )
        }
        .onDelete(perform: deleteAction)
        .onMove(perform: onMove)
    }

    // MARK: Private

    private let items: [Item]
    private let canDelete: @MainActor @Sendable (Item) -> Bool
    private let onDelete: ItemDeletionAction<Item>?
    private let onMove: ((IndexSet, Int) -> Void)?
    private let row: (Item) -> Row

    @State private var deletingItemIDs: Set<Item.ID> = []

    private var deleteAction: ((IndexSet) -> Void)? {
        onDelete.map { _ in
            { indexSet in
                let itemsToDelete = indexSet.map { items[$0] }
                for itemToDelete in itemsToDelete {
                    delete(itemToDelete)
                }
            }
        }
    }

    private func delete(_ item: Item) {
        guard deletingItemIDs.insert(item.id).inserted else {
            return
        }
        guard let operation = onDelete?(item) else {
            deletingItemIDs.remove(item.id)
            return
        }

        Task { @MainActor in
            await operation()
            deletingItemIDs.remove(item.id)
        }
    }
}

public struct NoorSection<Item: Identifiable, ListItem: View>: View {
    // MARK: Lifecycle

    /// - Parameter footerLink: Ends the footer with a link, such as "Learn more".
    public init(
        title: String? = nil,
        footer: String? = nil,
        footerLink: NoorTextLink? = nil,
        isExpanded: Binding<Bool>? = nil,
        _ items: [Item],
        onDelete: ItemDeletionAction<Item>? = nil,
        onMove: ((IndexSet, Int) -> Void)? = nil,
        @ViewBuilder listItem: @escaping (Item) -> ListItem
    ) {
        self.title = title
        self.footer = footer
        self.footerLink = footerLink
        self.isExpanded = isExpanded
        isEmpty = items.isEmpty
        rows = NoorListRows(
            items,
            onDelete: onDelete,
            onMove: onMove,
            row: listItem
        )
    }

    // MARK: Public

    public var body: some View {
        if !isEmpty {
            NoorBasicSection(title: title, footer: footer, footerLink: footerLink, isExpanded: isExpanded) {
                rows
            }
        }
    }

    // MARK: Internal

    let title: String?
    let footer: String?
    let footerLink: NoorTextLink?
    let isExpanded: Binding<Bool>?
    let isEmpty: Bool
    let rows: NoorListRows<Item, ListItem>
}

public extension View {
    @ViewBuilder
    func noorDeleteSwipeAction(
        isEnabled: Bool = true,
        action: @escaping Action
    ) -> some View {
        if isEnabled {
            modifier(NoorDeleteSwipeActionModifier(action: action))
                .deleteDisabled(false)
        } else {
            deleteDisabled(true)
        }
    }
}

private struct NoorDeleteSwipeActionModifier: ViewModifier {
    let action: Action

    @ScaledMetric(relativeTo: .body) private var minimumContentHeight = 36

    func body(content: Content) -> some View {
        content
            .frame(minHeight: minimumContentHeight)
            .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                Button(role: .destructive, action: action) {
                    Label(l("button.delete"), systemImage: NoorSystemImage.delete.rawValue)
                }
            }
    }
}

/// Swipe, Edit mode, and the row's own controls share one delete, so a row is deleted once at a time.
private struct NoorDeletableRow<Content: View>: View {
    let content: Content
    let isDeleteEnabled: Bool
    let delete: Action

    var body: some View {
        content
            .environment(\.noorListRowDelete, availableDelete)
            .noorDeleteSwipeAction(isEnabled: isDeleteEnabled, action: delete)
    }

    private var availableDelete: Action? {
        guard isDeleteEnabled else {
            return nil
        }
        return delete
    }
}

private struct NoorListRowDeleteKey: EnvironmentKey {
    static let defaultValue: Action? = nil
}

extension EnvironmentValues {
    /// Deletes the enclosing `NoorListRows` row, or `nil` when it can't be deleted right now.
    var noorListRowDelete: Action? {
        get { self[NoorListRowDeleteKey.self] }
        set { self[NoorListRowDeleteKey.self] = newValue }
    }
}
