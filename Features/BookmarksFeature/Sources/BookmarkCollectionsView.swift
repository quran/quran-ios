//
//  BookmarkCollectionsView.swift
//

import AnnotationsService
import Localization
import NoorUI
import QuranAnnotations
import SwiftUI
import UIx

@MainActor
struct BookmarkCollectionsView: View {
    @StateObject var viewModel: BookmarkCollectionsViewModel

    init(viewModel: BookmarkCollectionsViewModel) {
        _viewModel = StateObject(wrappedValue: viewModel)
    }

    var body: some View {
        BookmarkCollectionsContent(viewModel: viewModel)
            .enableToastPresenter()
    }
}

@MainActor
private struct BookmarkCollectionsContent: View {
    @ObservedObject var viewModel: BookmarkCollectionsViewModel

    @Environment(\.showToast) private var showToast
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack {
            // Not while loading: the list would look like one with nothing saved.
            if viewModel.hasLoaded {
                list
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .task { await viewModel.start() }
        .collectionNameAlert(
            l("bookmarks.collections.add"),
            state: $viewModel.nameAlert,
            name: $viewModel.newCollectionName,
            submit: { await show(viewModel.createPendingCollection()) }
        )
        .readingBookmarkNameAlert(
            slot: $viewModel.renamingReadingBookmark,
            name: $viewModel.readingBookmarkName,
            submit: { await viewModel.renameReadingBookmark(in: $0) }
        )
        .collectionNameAlert(
            l("bookmarks.collections.rename"),
            state: $viewModel.renameAlert,
            name: $viewModel.renamedCollectionName,
            submit: { await viewModel.renamePendingCollection() }
        )
        .collectionDeleteConfirmation(
            item: $viewModel.collectionPendingDeletion,
            delete: { await viewModel.deleteCollection($0) }
        )
        .destructiveConfirmation(
            l("bookmarks.delete-all"),
            actionTitle: l("bookmarks.delete-all"),
            item: $viewModel.collectionPendingRemoveAll,
            message: { DeleteAllConfirmation.message(collectionName: $0.displayName) },
            action: { await viewModel.removeAllAyahs(from: $0) }
        )
        .destructiveConfirmation(
            l("bookmarks.delete-all"),
            actionTitle: l("bookmarks.delete-all"),
            item: $viewModel.highlightColorPendingRemoveAll,
            message: { DeleteAllConfirmation.message(highlightColor: $0) },
            action: { await viewModel.removeAllHighlights($0) }
        )
        .errorAlert(error: $viewModel.error)
        .environment(\.editMode, $viewModel.editMode)
    }

    private var list: some View {
        NoorList {
            if viewModel.showsOldPageBookmarksTip {
                Section {
                    oldPageBookmarksTip
                        .tipCardListRow()
                }
            }

            if let readingBookmarks = viewModel.readingBookmarks {
                ReadingBookmarksSection(
                    bookmarks: readingBookmarks.enabled,
                    isEditing: viewModel.editMode.isEditing,
                    select: { viewModel.selectReadingBookmark($0) },
                    rename: { viewModel.presentRenameReadingBookmark($0) },
                    clear: { await show(viewModel.clearReadingBookmark($0)) },
                    delete: { await show(viewModel.deleteReadingBookmark($0)) },
                    add: { viewModel.addReadingBookmark() }
                )
            }

            NoorBasicSection(
                title: l("bookmarks.highlights"),
                description: highlightsDescription
            ) {
                HighlightColorsView(
                    items: highlightColors,
                    selectColor: { viewModel.showHighlights($0) },
                    removeAll: { viewModel.requestRemoveAllHighlights($0) }
                )
            }

            collectionsSection
        }
        .noorListIconColumn()
        .animation(reduceMotion ? nil : NoorAnimation.standard, value: viewModel.showsOldPageBookmarksTip)
        .refreshable(isEnabled: viewModel.canRefresh) { await viewModel.refresh() }
    }

    /// The release whose page bookmarks became Old Page Bookmarks.
    private var pageBookmarksVersion: String {
        [3, 0].map { NumberFormatter.shared.format($0) }.joined(separator: ".")
    }

    private var oldPageBookmarksTip: some View {
        TipCard(
            title: l("bookmarks.old-page-bookmarks-tip.title"),
            text: lFormat("bookmarks.old-page-bookmarks-tip.text", pageBookmarksVersion),
            image: .book,
            action: TipCard.Action(l("bookmarks.old-page-bookmarks.open")) { viewModel.openOldPageBookmarks() },
            link: TipCard.Action(l("bookmarks.what-changed")) { viewModel.openWhatChanged() },
            dismiss: { viewModel.dismissOldPageBookmarksTip() }
        )
    }

    private var collectionsSection: some View {
        NoorBasicSection(title: l("bookmarks.collections"), description: collectionsDescription) {
            // First, so a long list keeps it in reach.
            NoorListItem(
                image: .init(.plusCircle, color: .accentColor),
                title: .text(l("bookmarks.collections.new")),
                titleColor: .accentColor,
                action: .sync { viewModel.presentAddCollection() }
            )
            .deleteDisabled(true)

            if viewModel.displayedCollections.isEmpty {
                NoorListEmptyState(
                    title: l("bookmarks.collections.no-data.title"),
                    text: l("bookmarks.collections.no-data.text"),
                    image: .star
                )
            }

            NoorListRows(
                viewModel.displayedCollections,
                canDelete: { $0.canDelete },
                onDelete: { collection in
                    { await viewModel.requestDeleteCollection(collection) }
                }
            ) { collection in
                collectionRow(
                    title: collection.displayName,
                    image: collection.displayImage,
                    imageColor: collection.displayImageColor,
                    count: collection.bookmarks.count,
                    action: { viewModel.showCollection(collection) }
                )
                .noorItemContextMenu(
                    isEnabled: viewModel.isItemMenuEnabled,
                    open: { viewModel.showCollection(collection) },
                    rename: renameAction(for: collection),
                    deleteAll: removeAllAction(for: collection)
                )
            }
        }
    }

    private var highlightsDescription: String? {
        BookmarkSectionDescription.text(
            l("bookmarks.highlights.section-description"),
            itemCount: viewModel.highlights.count
        )
    }

    /// Counts saved ayahs, not collections: Favorites is there from the start.
    private var collectionsDescription: String? {
        BookmarkSectionDescription.text(
            l("bookmarks.collections.section-description"),
            itemCount: viewModel.savedAyahCount
        )
    }

    private var highlightColors: [HighlightColorsView.Item] {
        HighlightColor.sortedByUsage(in: viewModel.highlights.values).map { color in
            HighlightColorsView.Item(
                color: color,
                count: viewModel.highlights.values.count { $0 == color },
                canRemoveAll: viewModel.canRemoveAllHighlights(color)
            )
        }
    }

    private func renameAction(for collection: AyahBookmarkCollection) -> (@MainActor () -> Void)? {
        guard collection.canRename else {
            return nil
        }
        return { viewModel.presentRenameCollection(collection) }
    }

    private func removeAllAction(for collection: AyahBookmarkCollection) -> (@MainActor () -> Void)? {
        guard viewModel.canRemoveAllAyahs(from: collection) else {
            return nil
        }
        return { viewModel.requestRemoveAllAyahs(from: collection) }
    }

    private func show(_ toast: Toast?) {
        if let toast {
            showToast?(toast)
        }
    }

    private func collectionRow(
        title: String,
        image: NoorSystemImage,
        imageColor: Color,
        count: Int,
        action: @escaping Action
    ) -> some View {
        NoorListItem(
            image: .init(image, color: imageColor),
            title: .text(title),
            subtitle: .init(
                text: .text(NumberFormatter.shared.format(count)),
                location: .trailing
            ),
            accessory: .disclosureIndicator,
            action: .sync { action() }
        )
    }
}
