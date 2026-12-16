#if QURAN_SYNC
//
//  AyahMenuReadingBookmarkButton.swift
//

import Localization
import QuranAnnotations
import QuranKit
import SwiftUI
import UIx

/// The ayah menu's reading bookmark button, in the tiles' gray: its main part sets, moves, or removes the likely
/// reading, and its trailing chevron opens every reading bookmark.
struct AyahMenuReadingBookmarkButton: View {
    // MARK: Internal

    let state: AyahMenuUI.ReadingBookmarkState
    let toggle: AsyncAction
    let showAll: AsyncAction

    var body: some View {
        HStack(spacing: 0) {
            main
            Divider()
                .padding(.vertical, dividerVerticalPadding)
            showAllButton
        }
        // The divider and the trailing button take the main part's height.
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.tertiarySystemFill)
        .clipShape(RoundedRectangle(cornerRadius: AyahMenuTileButtonStyle.cornerRadius, style: .continuous))
    }

    // MARK: Private

    /// Insets the icon like the tiles above inset theirs, and leaves the text room for long words at accessibility
    /// sizes, like German's "verschieben".
    private static let horizontalPadding = 12.0

    /// Keeps the trailing button a comfortable target that still leaves room for the text at accessibility sizes.
    private static let maximumTrailingWidth = 56.0

    @ScaledMetric private var trailingWidth = 46.0
    @ScaledMetric private var dividerVerticalPadding = 10.0

    /// Only selecting several ayahs disables the list, which the whole row did before.
    private var isShowAllEnabled: Bool {
        if case .disabled = state {
            return false
        }
        return true
    }

    @ViewBuilder private var main: some View {
        switch state {
        case .disabled(let message):
            AyahMenuRow(
                title: l("ayah.menu.reading-bookmark.title"),
                subtitle: .text(message),
                subtitlePlacement: .below,
                horizontalPadding: Self.horizontalPadding,
                isEnabled: false,
                action: toggle
            ) {
                ReadingBookmarkIcon(style: .outline)
            }
        case .loading:
            AyahMenuRow(
                title: l("ayah.menu.reading-bookmark.title"),
                subtitlePlacement: .below,
                horizontalPadding: Self.horizontalPadding,
                isEnabled: false,
                action: toggle
            ) {
                ReadingBookmarkIcon(style: .outline)
            }
        case .available(let row):
            AyahMenuRow(
                title: row.title,
                subtitle: row.subtitle,
                subtitleLines: row.subtitleLines,
                subtitlePlacement: .below,
                horizontalPadding: Self.horizontalPadding,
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
            // The title alone, like "Move here"; the value says which reading and where, as the icon and subtitle do.
            .accessibilityLabel(row.title)
            .accessibilityValue(row.accessibilityValue)
        }
    }

    private var showAllButton: some View {
        AsyncButton(action: showAll) {
            NoorSystemImage.allReadingBookmarks.image
                .font(.body.weight(.semibold))
                .foregroundColor(isShowAllEnabled ? .label : .tertiaryLabel)
                .frame(width: min(trailingWidth, Self.maximumTrailingWidth))
                .frame(maxHeight: .infinity)
                .contentShape(Rectangle())
        }
        .buttonStyle(BackgroundHighlightingStyle())
        .disabled(!isShowAllEnabled)
        .accessibilityLabel(l("bookmarks.reading.title"))
    }
}

extension AyahMenuUI.ReadingBookmarkRow {
    /// The reading's name, if it has one, and where it is, like "Khatmah · at Al-Fātihah, Ayah 5" or "Saved here".
    ///
    /// Every location has one, so the button keeps its height when the reading moves here or away.
    var subtitle: MultipartText {
        guard let name else {
            return locationText
        }
        return .localizedFormat("ayah.menu.reading-bookmark.subtitle", .text(name), locationText)
    }

    /// The subtitle's lines where it doesn't fit one: the name over where it is, so no line starts or ends with the
    /// dot between them. Empty when the subtitle has nothing to break.
    var subtitleLines: [MultipartText] {
        guard let name else {
            return []
        }
        return [.text(name), locationText]
    }

    /// Which reading and where it is, which the icon's color and fill and the subtitle show, then the New badge if it
    /// shows, like "Teal reading bookmark, at Al-Fātihah, Ayah 5".
    var accessibilityValue: String {
        let value = lFormat("ayah.menu.reading-bookmark.accessibility-value", displayName, locationText.accessibilityText)
        guard showsNewBadge else {
            return value
        }
        return [value, l("ayah.menu.reading-bookmark.new")].joined(separator: l("list.separator.comma"))
    }

    /// Where the reading is: here, elsewhere, or not placed yet.
    private var locationText: MultipartText {
        switch location {
        case .here:
            .text(l("bookmarks.reading.saved-here"))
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
    AyahMenuReadingBookmarkButton(
        state: .available(.init(
            slot: .teal,
            title: "Move here",
            name: nil,
            location: .elsewhere(.page(Quran.hafsMadani1405.pages[20])),
            showsNewBadge: false
        )),
        toggle: {},
        showAll: {}
    )
    .padding(.horizontal, 12)
    .frame(width: 320)
}

#Preview("Remove · Named · XXXL") {
    AyahMenuReadingBookmarkButton(
        state: .available(.init(slot: .orange, title: "Remove", name: "Khatmah", location: .here, showsNewBadge: false)),
        toggle: {},
        showAll: {}
    )
    .padding(.horizontal, 12)
    .frame(width: 320)
    .environment(\.dynamicTypeSize, .accessibility3)
}

#Preview("Loading") {
    AyahMenuReadingBookmarkButton(state: .loading, toggle: {}, showAll: {})
        .padding(.horizontal, 12)
        .frame(width: 320)
}

#Preview("Disabled") {
    AyahMenuReadingBookmarkButton(state: .disabled(message: "Select a single Ayah"), toggle: {}, showAll: {})
        .padding(.horizontal, 12)
        .frame(width: 320)
}

#Preview("New · Not placed") {
    AyahMenuReadingBookmarkButton(
        state: .available(.init(slot: .teal, title: "Set here", name: nil, location: .unplaced, showsNewBadge: true)),
        toggle: {},
        showAll: {}
    )
    .padding(.horizontal, 12)
    .frame(width: 320)
}
#endif
