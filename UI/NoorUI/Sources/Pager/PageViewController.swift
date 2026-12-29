//
//  PageViewController.swift
//
//
//  Created by Mohamed Afifi on 2023-12-23.
//

import SwiftUI
import UIKit

/// Pages horizontally through the elements of a `ForEach`, in the environment's layout direction.
///
/// A loaded page keeps its content until its element changes: SwiftUI updates of the pager don't build it again. The
/// content has to observe whatever else it depends on.
///
/// `transitionStyle` and `navigationOrientation` are part of the API for other styles; only horizontal scrolling is
/// implemented.
public struct PageViewController<Element, Content>: View
    where Element: Identifiable,
    Element: Equatable,
    Content: View
{
    // MARK: Lifecycle

    public init(
        transitionStyle: UIPageViewController.TransitionStyle,
        navigationOrientation: UIPageViewController.NavigationOrientation,
        interPageSpacing: CGFloat,
        animated: Bool,
        selection: Binding<Element>,
        onVisiblePageChanged: @escaping () -> Void = {},
        @ViewBuilder forEach: () -> ForEach<[Element], Element.ID, Content>
    ) {
        assert(transitionStyle == .scroll && navigationOrientation == .horizontal, "Only horizontal scrolling is supported")
        self.interPageSpacing = interPageSpacing
        self.animated = animated
        self.onVisiblePageChanged = onVisiblePageChanged
        _selection = selection
        self.forEach = forEach()
    }

    // MARK: Public

    public var body: some View {
        _PageViewController<Element, Content>(
            interPageSpacing: interPageSpacing,
            animated: animated,
            forEach: forEach,
            onVisiblePageChanged: onVisiblePageChanged,
            selection: $selection
        )
    }

    // MARK: Internal

    let interPageSpacing: CGFloat
    let animated: Bool
    let onVisiblePageChanged: () -> Void

    @Binding var selection: Element
    let forEach: ForEach<[Element], Element.ID, Content>
}

private struct _PageViewController<Element, Content>: UIViewControllerRepresentable
    where
    Element: Identifiable,
    Element: Equatable,
    Content: View
{
    let interPageSpacing: CGFloat
    let animated: Bool

    let forEach: ForEach<[Element], Element.ID, Content>
    let onVisiblePageChanged: () -> Void
    @Binding var selection: Element

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeUIViewController(context: Context) -> PagingViewController {
        let coordinator = context.coordinator
        let viewController = PagingViewController(interPageSpacing: interPageSpacing, selection: selection.id)
        viewController.onSelectionOutdated = { [weak coordinator] in coordinator?.select($0) }
        viewController.onVisiblePageChanged = { [weak coordinator] in coordinator?.parent.onVisiblePageChanged() }
        return viewController
    }

    func updateUIViewController(_ viewController: PagingViewController, context: Context) {
        let changedPages = context.coordinator.update(self)
        viewController.update(
            pageIDs: context.coordinator.pageIDs,
            changedPages: changedPages,
            selection: selection.id,
            isRightToLeft: context.environment.layoutDirection == .rightToLeft,
            animated: animated,
            makePage: makePage
        )
    }

    static func dismantleUIViewController(_ viewController: PagingViewController, coordinator: Coordinator) {
        // The selection may already belong to a new pager. This also silences reports that are already queued.
        viewController.onSelectionOutdated = nil
        viewController.onVisiblePageChanged = nil
    }

    private func makePage(at index: Int) -> UIViewController {
        PageHostingController(content: forEach.content(forEach.data[index]))
    }
}

/// Hosts a page's content until the pager unloads the page.
private final class PageHostingController<Content: View>: UIHostingController<PageRoot<Content>> {
    // MARK: Lifecycle

    init(content: Content) {
        super.init(rootView: PageRoot(content: content))
        view.backgroundColor = .clear
        _disableSafeArea = true
    }

    @available(*, unavailable)
    @objc
    dynamic required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: Internal

    override func willMove(toParent parent: UIViewController?) {
        super.willMove(toParent: parent)
        if parent == nil {
            // UIKit can keep the last touched page's view until the next touch. The preferences its content sets,
            // such as the actions that find the verse at a point, would stay in effect after the page is gone.
            rootView.content = nil
            view.layoutIfNeeded()
        }
    }
}

private struct PageRoot<Content: View>: View {
    var content: Content?

    var body: some View {
        content
    }
}

// MARK: - Coordinator

extension _PageViewController {
    final class Coordinator {
        // MARK: Lifecycle

        init(_ parent: _PageViewController) {
            self.parent = parent
            pageIDs = parent.forEach.data.map(\.id)
        }

        // MARK: Internal

        private(set) var parent: _PageViewController
        /// Kept across updates, since there can be thousands of pages.
        private(set) var pageIDs: [AnyHashable]

        /// Returns the pages whose elements changed but kept their IDs.
        func update(_ parent: _PageViewController) -> Set<AnyHashable> {
            let oldElements = self.parent.forEach.data
            let elements = parent.forEach.data
            self.parent = parent
            guard elements != oldElements else {
                return []
            }
            let oldElementsByID = Dictionary(zip(pageIDs, oldElements), uniquingKeysWith: { first, _ in first })
            pageIDs = elements.map(\.id)
            return Set(zip(pageIDs, elements).filter { id, element in
                oldElementsByID[id].map { $0 != element } ?? false
            }.map(\.0))
        }

        func select(_ index: Int) {
            let elements = parent.forEach.data
            guard elements.indices.contains(index), elements[index] != parent.selection else {
                return
            }
            parent.selection = elements[index]
        }
    }
}

private struct PagerPreview: View {
    struct Page: Identifiable, Equatable { let id: Int }

    // MARK: Internal

    let pages = (0 ..< 604).map(Page.init)
    @State var currentPage = Page(id: 45)

    var body: some View {
        PageViewController(
            transitionStyle: .scroll,
            navigationOrientation: .horizontal,
            interPageSpacing: 10,
            animated: true,
            selection: $currentPage
        ) {
            ForEach(pages) { page in
                VStack {
                    Text("Top")
                    Spacer()
                    Text("Page: \(page.id)")
                    Spacer()
                    Text("Top")
                }
                .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity)
                .background(page.id % 2 == 0 ? Color.red : Color.green)
            }
        }
        .ignoresSafeArea()
        .background(Color.blue)
        .border(Color.purple)
    }
}

#Preview {
    PagerPreview()
}
