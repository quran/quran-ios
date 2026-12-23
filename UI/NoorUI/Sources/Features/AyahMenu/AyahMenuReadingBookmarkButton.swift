//
//  AyahMenuReadingBookmarkButton.swift
//

import Localization
import QuranAnnotations
import QuranKit
import SwiftUI
import UIx

/// The reading bookmark button, in the ayah menu and the reader bar's popover: its main part sets, moves, or removes
/// the likely reading, and its trailing chevron opens every reading bookmark.
public struct AyahMenuReadingBookmarkButton: View {
    // MARK: Lifecycle

    public init(
        state: AyahMenuUI.ReadingBookmarkState,
        fill: Fill = .tertiary,
        cornerRadius: CGFloat? = nil,
        toggle: @escaping AsyncAction,
        showAll: @escaping AsyncAction
    ) {
        self.state = state
        self.fill = fill
        self.cornerRadius = cornerRadius ?? AyahMenuTileButtonStyle.cornerRadius
        self.toggle = toggle
        self.showAll = showAll
    }

    // MARK: Public

    public enum Fill {
        case tertiary
        /// For a container whose surface is the button's, like a popover holding only this button.
        case none
    }

    public var body: some View {
        HStack(spacing: 0) {
            main
            Divider()
                .padding(.vertical, dividerVerticalPadding)
            showAllButton
        }
        // The divider and the trailing button take the main part's height.
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(fill == .tertiary ? Color.tertiarySystemFill : Color.clear)
        // The halves' pressed highlights take these corners too.
        .clipShapeConcentric(minimumRadius: cornerRadius)
    }

    // MARK: Internal

    let state: AyahMenuUI.ReadingBookmarkState
    let fill: Fill
    let cornerRadius: CGFloat
    let toggle: AsyncAction
    let showAll: AsyncAction

    // MARK: Private

    /// Matches the tiles' icon inset and leaves room for long words like German's "verschieben" at accessibility sizes.
    private static let horizontalPadding = 12.0

    /// Keeps the trailing button a comfortable target that still leaves room for the text at accessibility sizes.
    private static let maximumTrailingWidth = 56.0

    @ScaledMetric private var trailingWidth = 46.0
    @ScaledMetric private var dividerVerticalPadding = 10.0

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
            // The value says which reading and where, as the icon and subtitle do.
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
    /// Like "Khatmah · at Al-Fātihah, Ayah 5" or "Saved here". Every location has one, so the button keeps its height
    /// when the reading moves here or away.
    var subtitle: MultipartText {
        guard let name = customName else {
            return locationText
        }
        return "\(name)\(l("sync.separator"))\(locationText)"
    }

    /// The name over where it is, for where the subtitle doesn't fit one line, so no line starts or ends with the dot.
    var subtitleLines: [MultipartText] {
        guard let name = customName else {
            return []
        }
        return [.text(name), locationText]
    }

    /// What the icon and subtitle show, then the New badge, like "Reading Bookmark 1, at Al-Fātihah, Ayah 5".
    var accessibilityValue: String {
        let parts = [accessibilityDescription, locationText.accessibilityText]
            + (showsNewBadge ? [l("ayah.menu.reading-bookmark.new")] : [])
        return parts.joined(separator: l("list.separator.comma"))
    }

    /// The reader button uses the default name as its label unless the user has named the bookmark.
    public var readerAccessibilityLabel: String {
        customName == nil ? slot.displayName : l("ayah.menu.reading-bookmark.title")
    }

    /// VoiceOver reads the custom name, if any, and the location after the reader button's label.
    public var nameAndLocationAccessibilityText: String {
        [customName, locationText.accessibilityText].compactMap { $0 }.joined(separator: l("list.separator.comma"))
    }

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

#Preview("No fill") {
    AyahMenuReadingBookmarkButton(
        state: .available(.init(
            slot: .orange,
            title: "Move here",
            name: "Khatmah",
            location: .elsewhere(.page(Quran.hafsMadani1405.pages[20])),
            showsNewBadge: false
        )),
        fill: .none,
        toggle: {},
        showAll: {}
    )
    .padding(4)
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
