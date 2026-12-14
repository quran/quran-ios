#if QURAN_SYNC
//
//  AyahMenuReadingBookmarkRow.swift
//

import Localization
import QuranAnnotations
import QuranKit
import SwiftUI
import UIx

/// The ayah menu's reading bookmark row: its main part sets, moves, or removes the likely reading, and its trailing
/// button opens every reading bookmark. The main part is disabled until the bookmarks load.
struct AyahMenuReadingBookmarkRow: View {
    // MARK: Internal

    let state: AyahMenuUI.ReadingBookmarkState
    let toggle: AsyncAction
    let showAll: AsyncAction

    var body: some View {
        switch state {
        case .disabled(let message):
            AyahMenuRow(
                title: l("ayah.menu.reading-bookmark.title"),
                subtitle: .text(message),
                subtitlePlacement: .below,
                isEnabled: false,
                action: showAll
            ) {
                Image(uiImage: ReadingBookmarkIcon.image(style: .outline, badge: .ellipsis))
            }
        case .loading:
            split {
                AyahMenuRow(
                    title: l("ayah.menu.reading-bookmark.title"),
                    subtitlePlacement: .below,
                    isEnabled: false,
                    action: toggle
                ) {
                    ReadingBookmarkIcon(style: .outline)
                }
            }
        case .available(let row):
            split {
                AyahMenuRow(
                    title: row.title,
                    subtitle: subtitle(of: row),
                    subtitlePlacement: .below,
                    isDestructive: row.location == .here,
                    action: toggle,
                    accessory: row.showsNewBadge
                        ? NoorTagView(NoorTag(title: l("ayah.menu.reading-bookmark.new"), tone: .accent), style: .filled)
                        : nil
                ) {
                    // Filled only when the reading is on this ayah, like the reader's bookmark button.
                    ReadingBookmarkIcon(style: row.location == .here ? .filled : .outline)
                        .foregroundColor(row.slot.swiftUIColor)
                }
                .accessibilityValue(row.displayName)
            }
        }
    }

    // MARK: Private

    /// Keeps the trailing button a comfortable target that still leaves room for the text at accessibility sizes.
    private static let maximumTrailingWidth = 88.0

    @ScaledMetric private var trailingWidth = 56.0
    @ScaledMetric private var dividerVerticalPadding = 10.0
    @ScaledMetric private var showAllGlyphSize = 24.0

    private var showAllButton: some View {
        AsyncButton(action: showAll) {
            Image(uiImage: ReadingBookmarkIcon.image(style: .outline, badge: .ellipsis))
                .resizable()
                .scaledToFit()
                .frame(width: showAllGlyphSize, height: showAllGlyphSize)
                .foregroundColor(.label)
                .frame(width: min(trailingWidth, Self.maximumTrailingWidth))
                .frame(maxHeight: .infinity)
                .contentShape(Rectangle())
        }
        .buttonStyle(BackgroundHighlightingStyle())
        .accessibilityLabel(l("bookmarks.reading.title"))
    }

    /// The main part beside the trailing button that opens every reading bookmark.
    private func split(@ViewBuilder main: () -> some View) -> some View {
        HStack(spacing: 0) {
            main()
            Divider()
                .padding(.vertical, dividerVerticalPadding)
            showAllButton
        }
        // The divider and the trailing button take the main part's height.
        .fixedSize(horizontal: false, vertical: true)
        // The other rows decide the menu's width; this one wraps its text to fit it.
        .frame(idealWidth: 0, maxWidth: .infinity, alignment: .leading)
    }

    private func subtitle(of row: AyahMenuUI.ReadingBookmarkRow) -> MultipartText? {
        switch row.location {
        case .here:
            nil
        case .unplaced:
            .text(l("bookmarks.reading.not-placed"))
        case .elsewhere(.ayah(let ayah)):
            .localizedFormat("bookmarks.reading.location", "\(ayah: ayah)")
        case .elsewhere(.page(let page)):
            .localizedFormat("bookmarks.reading.location", "\(page: page)")
        }
    }
}

#Preview("Move here") {
    AyahMenuReadingBookmarkRow(
        state: .available(.init(
            slot: .teal,
            title: "Move Reading Bookmark Here",
            displayName: "Teal",
            location: .elsewhere(.page(Quran.hafsMadani1405.pages[20])),
            showsNewBadge: false
        )),
        toggle: {},
        showAll: {}
    )
}

#Preview("Remove · XXXL") {
    AyahMenuReadingBookmarkRow(
        state: .available(.init(slot: .orange, title: "Remove Khatmah", displayName: "Khatmah", location: .here, showsNewBadge: false)),
        toggle: {},
        showAll: {}
    )
    .environment(\.dynamicTypeSize, .accessibility3)
}

#Preview("Loading") {
    AyahMenuReadingBookmarkRow(state: .loading, toggle: {}, showAll: {})
}

#Preview("New · Not placed") {
    AyahMenuReadingBookmarkRow(
        state: .available(.init(
            slot: .teal,
            title: "Set Reading Bookmark Here",
            displayName: "Teal",
            location: .unplaced,
            showsNewBadge: true
        )),
        toggle: {},
        showAll: {}
    )
}
#endif
