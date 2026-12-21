import Localization
import QuranAnnotations
import QuranKit
import QuranLocalization
import SwiftUI
import UIx

@MainActor
public struct ContinueReadingSection: View {
    public init(
        title: String,
        readingBookmarks: [PlacedReadingBookmark],
        lastPages: [LastPage],
        selectReadingBookmark: @escaping (PlacedReadingBookmark) -> Void,
        selectLastPage: @escaping (LastPage) -> Void,
        deleteReadingBookmark: ItemDeletionAction<PlacedReadingBookmark>? = nil,
        renameReadingBookmark: ((PlacedReadingBookmark) -> Void)? = nil
    ) {
        self.title = title
        self.readingBookmarks = readingBookmarks
        self.lastPages = lastPages
        self.selectReadingBookmark = selectReadingBookmark
        self.selectLastPage = selectLastPage
        self.deleteReadingBookmark = deleteReadingBookmark
        self.renameReadingBookmark = renameReadingBookmark
    }

    private let title: String
    private let readingBookmarks: [PlacedReadingBookmark]
    private let lastPages: [LastPage]
    private let selectReadingBookmark: (PlacedReadingBookmark) -> Void
    private let deleteReadingBookmark: ItemDeletionAction<PlacedReadingBookmark>?
    private let renameReadingBookmark: ((PlacedReadingBookmark) -> Void)?
    @Environment(\.editMode) private var editMode
    private let selectLastPage: (LastPage) -> Void

    @State private var bookmarksExpanded = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric private var spacing = 8
    @ScaledMetric private var dotSize = 12
    @ScaledMetric private var minimumButtonHeight = 44

    public var body: some View {
        if hasContent {
            Section {
                bookmarks
                if !lastPages.isEmpty {
                    recentPages
                        .overlay(alignment: .top) {
                            if !readingBookmarks.isEmpty {
                                Divider().padding(.horizontal)
                            }
                        }
                        .listRowInsets(EdgeInsets())
                        .listRowSeparator(.hidden)
                }
            } header: {
                Text(title)
                    .font(.headline)
                    .foregroundColor(.secondaryLabel)
            }
            .buttonStyle(.plain)
            .textCase(nil)
        }
    }

    private var hasContent: Bool {
        !readingBookmarks.isEmpty || !lastPages.isEmpty
    }

    /// Editing shows every bookmark, so each one can be deleted.
    private var isEditingBookmarks: Bool {
        deleteReadingBookmark != nil && editMode?.wrappedValue.isEditing == true
    }

    private var visibleBookmarks: [SlotIdentifiedBookmark] {
        let showsAll = bookmarksExpanded || isEditingBookmarks
        return readingBookmarks.prefix(showsAll ? readingBookmarks.count : 1).map(SlotIdentifiedBookmark.init)
    }

    private var deleteVisibleBookmark: ItemDeletionAction<SlotIdentifiedBookmark>? {
        guard let deleteReadingBookmark else {
            return nil
        }
        return { deleteReadingBookmark($0.bookmark) }
    }

    @ViewBuilder
    private var bookmarks: some View {
        NoorListRows(visibleBookmarks, onDelete: deleteVisibleBookmark) { item in
            ContinueReadingBookmarkRow(bookmark: item.bookmark) {
                selectReadingBookmark(item.bookmark)
            }
            .noorItemContextMenu(
                isEnabled: !isEditingBookmarks,
                open: { selectReadingBookmark(item.bookmark) },
                rename: renameReadingBookmark.map { rename in { rename(item.bookmark) } }
            )
        }
        if readingBookmarks.count > 1, !isEditingBookmarks {
            Button {
                withAnimation(reduceMotion ? nil : NoorAnimation.standard) {
                    bookmarksExpanded.toggle()
                }
            } label: {
                HStack {
                    if bookmarksExpanded {
                        Spacer(minLength: 0)
                        Text(l("bookmarks.reading.show-less"))
                        NoorSystemImage.collapse.image
                            .font(.caption.weight(.semibold))
                        Spacer(minLength: 0)
                    } else {
                        HStack(spacing: -spacing / 2) {
                            ForEach(Array(readingBookmarks.dropFirst()), id: \.slot) { bookmark in
                                Circle()
                                    .fill(bookmark.slot.swiftUIColor)
                                    .frame(width: dotSize, height: dotSize)
                                    .overlay(Circle().stroke(Color(uiColor: .secondarySystemGroupedBackground), lineWidth: 2))
                            }
                        }
                        Text(lFormat("bookmarks.reading.more-count", readingBookmarks.count - 1))
                        Spacer(minLength: 0)
                        NoorSystemImage.expand.image
                            .font(.caption.weight(.semibold))
                    }
                }
                .font(.subheadline.weight(.semibold))
                .foregroundColor(.secondaryLabel)
                .padding(.horizontal)
                .minimumTouchTarget()
                .animation(nil, value: bookmarksExpanded)
            }
            .listRowInsets(EdgeInsets())
            .listRowSeparator(.hidden, edges: .bottom)
            .accessibilityIdentifier("home.readingBookmarks.expand")
            .accessibilityValue(l(bookmarksExpanded ? "accessibility.expanded" : "accessibility.collapsed"))
        }
    }

    private var recentPages: some View {
        VStack(alignment: .leading) {
            HStack {
                NoorSystemImage.lastPage.image
                    .accessibilityHidden(true)
                Text(lFormat("home.recent-pages.title", NumberFormatter.shared.format(lastPages.count)))
            }
            .font(.subheadline.weight(.semibold))
            .foregroundColor(.secondaryLabel)
            .padding(.horizontal)
            .accessibilityElement(children: .combine)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack {
                    ForEach(lastPages) { lastPage in
                        RecentPageCapsule(page: lastPage.page, timestamp: lastPage.modifiedOn.timeAgo()) {
                            selectLastPage(lastPage)
                        }
                    }
                }
                .padding(.horizontal)
            }
        }
        .padding(.vertical)
    }
}

/// Keeps each row's identity tied to its slot, so moving a bookmark doesn't recreate its row.
private struct SlotIdentifiedBookmark: Identifiable {
    let bookmark: PlacedReadingBookmark

    var id: ReadingBookmarkSlot { bookmark.slot }
}

// MARK: - Previews

@MainActor
private struct ContinueReadingSectionPreview: View {
    let title: String
    var bookmarkCount = 3
    var showsRecentPages = true

    var body: some View {
        ContinueReadingSection(
            title: title,
            readingBookmarks: Array(Self.bookmarks.prefix(bookmarkCount)),
            lastPages: showsRecentPages ? Self.lastPages : [],
            selectReadingBookmark: { _ in },
            selectLastPage: { _ in }
        )
    }

    private static let referenceDate = Date()
    private static let lastPages: [LastPage] = [0, 4, 49].enumerated().map { index, pageIndex in
        let page = Quran.hafsMadani1405.pages[pageIndex]
        let timestamp = referenceDate.addingTimeInterval(-Double(index * 31 + 1) * 60)
        return LastPage(id: "preview-\(pageIndex)", page: page, modifiedOn: timestamp)
    }

    private static let bookmarks: [PlacedReadingBookmark] = [
        PlacedReadingBookmark(
            id: "preview-orange", slot: .orange,
            placement: .ayah(Quran.hafsMadani1405.suras[0].verses[5]),
            modifiedOn: referenceDate.addingTimeInterval(-36000)
        ),
        PlacedReadingBookmark(
            id: "preview-teal", slot: .teal,
            placement: .page(Quran.hafsMadani1405.pages[22]),
            modifiedOn: referenceDate.addingTimeInterval(-86400)
        ),
        PlacedReadingBookmark(
            id: "preview-red", slot: .red,
            placement: .ayah(Quran.hafsMadani1405.suras[35].verses[57]),
            modifiedOn: referenceDate.addingTimeInterval(-259_200)
        ),
    ]
}

#Preview {
    List {
        ContinueReadingSectionPreview(title: "Multiple reading bookmarks")

        ContinueReadingSectionPreview(title: "Single reading bookmark", bookmarkCount: 1)

        ContinueReadingSectionPreview(title: "No recent pages", showsRecentPages: false)

        ContinueReadingSectionPreview(title: "No reading bookmarks", bookmarkCount: 0)
    }
}
