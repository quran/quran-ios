//
//  QuranPaginationView.swift
//
//
//  Created by Mohamed Afifi on 2023-12-25.
//

import NoorUI
import QuranKit
import SwiftUI

public enum PagingStrategy {
    case singlePage
    case doublePage

    // MARK: Public

    /// The pages this strategy shows together with `page`: the page alone, or its spread of two.
    public func visiblePages(containing page: Page, in pages: [Page]) -> [Page] {
        guard let index = pages.firstIndex(of: page) else {
            return [page]
        }
        return Array(pages[visibleIndices(at: index, count: pages.count)])
    }

    // MARK: Internal

    /// The indices of the pages shown together with the page at `index`. Spreads pair pages in order from the first.
    func visibleIndices(at index: Int, count: Int) -> Range<Int> {
        switch self {
        case .singlePage:
            return index ..< index + 1
        case .doublePage:
            let first = index - index % 2
            return first ..< min(first + 2, count)
        }
    }
}

public struct QuranPaginationView<Content: View>: View {
    // MARK: Lifecycle

    public init(
        pagingStrategy: PagingStrategy,
        selection: Binding<[Page]>,
        pages: [Page],
        onVisiblePageChanged: @escaping () -> Void = {},
        content: @escaping (Page) -> Content
    ) {
        self.pagingStrategy = pagingStrategy
        _selection = selection
        self.pages = pages
        self.onVisiblePageChanged = onVisiblePageChanged
        self.content = content
    }

    // MARK: Public

    public var body: some View {
        Group {
            switch pagingStrategy {
            case .singlePage:
                QuranSinglePaginationView(
                    selection: singlePageSelection,
                    pages: pages,
                    onVisiblePageChanged: onVisiblePageChanged,
                    content: contentView
                )
            case .doublePage:
                QuranDoublePaginationView(
                    selection: $selection,
                    pages: pages,
                    onVisiblePageChanged: onVisiblePageChanged,
                    content: contentView
                )
            }
        }
        .environment(\.layoutDirection, .rightToLeft)
        .accessibilityIdentifier("pages")
        .themedBackground()
        .themedForeground()
        .populateThemeStyle()
        // Don't override the color scheme here: it becomes the pages' UIKit interface style, and the
        // bars' scroll edge effect adopts it (e.g. a light navigation bar in the dark Quiet theme).
        .appearanceModeThemeColors()
        .ignoresSafeArea()
    }

    // MARK: Private

    @Environment(\.layoutDirection) private var layoutDirection

    private let pagingStrategy: PagingStrategy

    @Binding private var selection: [Page]
    private let pages: [Page]
    private let onVisiblePageChanged: () -> Void

    @ViewBuilder private let content: (Page) -> Content

    private var singlePageSelection: Binding<Page> {
        Binding(
            get: { selection[0] },
            set: {
                let newSelection = [$0]
                guard newSelection != selection else { return }
                selection = newSelection
            }
        )
    }

    @ViewBuilder
    private func contentView(for page: Page) -> some View {
        content(page)
            .environment(\.layoutDirection, layoutDirection)
    }
}

private struct QuranDoublePaginationView<Content: View>: View {
    private struct DoublePage: Identifiable, Equatable {
        let first: Page
        let second: Page

        var id: [Page] { [first, second] }
    }

    // MARK: Internal

    @Binding var selection: [Page]
    let pages: [Page]
    let onVisiblePageChanged: () -> Void
    @ViewBuilder let content: (Page) -> Content

    var body: some View {
        PageViewController(
            transitionStyle: .scroll,
            navigationOrientation: .horizontal,
            interPageSpacing: ContentDimension.interPageSpacing,
            animated: true,
            selection: doublePageSelection,
            onVisiblePageChanged: onVisiblePageChanged
        ) {
            ForEach(doublePages) { doublePage in
                // Right to left: the first page is on the right, so its left side faces the second page.
                HStack(spacing: 0) {
                    QuranSeparators.PageSideSeparator(leading: true)
                    content(doublePage.first)
                        .pageInnerSide(.left)
                    QuranSeparators.PageMiddleSeparator()
                    content(doublePage.second)
                        .pageInnerSide(.right)
                    QuranSeparators.PageSideSeparator(leading: false)
                }
                .pageBackground()
            }
        }
    }

    // MARK: Private

    private var doublePageSelection: Binding<DoublePage> {
        Binding(
            get: {
                let pageIndex = selection.first.flatMap { pages.firstIndex(of: $0) } ?? 0
                return doublePage(at: pageIndex)
            },
            set: {
                let newSelection = [$0.first, $0.second]
                guard newSelection != selection else { return }
                selection = newSelection
            }
        )
    }

    private var doublePages: [DoublePage] {
        stride(from: 0, to: pages.count, by: 2).map(doublePage(at:))
    }

    private func doublePage(at pageIndex: Int) -> DoublePage {
        let spread = PagingStrategy.doublePage.visibleIndices(at: pageIndex, count: pages.count)
        return DoublePage(first: pages[spread.lowerBound], second: pages[spread.upperBound - 1])
    }
}

private struct QuranSinglePaginationView<Content: View>: View {
    // MARK: Internal

    @Binding var selection: Page
    let pages: [Page]
    let onVisiblePageChanged: () -> Void
    @ViewBuilder let content: (Page) -> Content

    var body: some View {
        PageViewController(
            transitionStyle: .scroll,
            navigationOrientation: .horizontal,
            interPageSpacing: ContentDimension.interPageSpacing,
            animated: true,
            selection: $selection,
            onVisiblePageChanged: onVisiblePageChanged
        ) {
            ForEach(pages) { page in
                Group {
                    if isRightSide(page) {
                        HStack(spacing: 0) {
                            QuranSeparators.PageSideSeparator(leading: true)
                            content(page)
                            QuranSeparators.PageMiddleSeparator()
                                .offset(x: middleOffset)
                                .padding(.leading, -middleOffset)
                        }
                    } else {
                        HStack(spacing: 0) {
                            content(page)
                            QuranSeparators.PageSideSeparator(leading: false)
                        }
                    }
                }
                .pageBackground()
            }
        }
    }

    // MARK: Private

    private var middleOffset: CGFloat {
        QuranSeparators.middleWidth
    }

    private func isRightSide(_ page: Page) -> Bool {
        page.isRightSide
    }
}

private extension View {
    /// iOS switches the app between light and dark for its app switcher snapshots, and the pager's background
    /// can keep the other one. A page that shows up later needs a background that matches its ink.
    func pageBackground() -> some View {
        themedBackground()
    }
}

extension Page: @retroactive Identifiable {
    public var id: Int { pageNumber }
}

struct QuranPaginationView_Previews: PreviewProvider {
    struct QuranPaginationViewPreview: View {
        static let quran = Quran.hafsMadani1405

        @State var selection = [quran.pages[0]]
        let pages = quran.pages

        let pagingStrategy: PagingStrategy

        var body: some View {
            QuranPaginationView(
                pagingStrategy: pagingStrategy,
                selection: $selection,
                pages: pages
            ) { page in
                ZStack {
                    VStack {
                        VStack(alignment: .leading) {
                            HStack {
                                Text("Page: \(page.pageNumber) left")
                                Spacer()
                                Text("Page: \(page.pageNumber) Right")
                            }
                            Spacer()
                            HStack {
                                Text("Page: \(page.pageNumber)")
                                Spacer()
                                Text("Page: \(page.pageNumber)")
                            }
                            Spacer()
                            HStack {
                                Text("Page: \(page.pageNumber)")
                                Spacer()
                                Text("Page: \(page.pageNumber)")
                            }
                        }
                    }
                }
            }
            .environment(\.layoutDirection, .rightToLeft)
        }
    }

    // MARK: Internal

    static var previews: some View {
        QuranPaginationViewPreview(pagingStrategy: .singlePage)
        QuranPaginationViewPreview(pagingStrategy: .doublePage)
    }
}
