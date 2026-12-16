//
//  AyahMenuView.swift
//  Quran
//
//  Created by Afifi, Mohamed on 7/10/21.
//  Copyright © 2021 Quran.com. All rights reserved.
//

import Localization
import QuranAnnotations
import SwiftUI
import UIx

#if !QURAN_SYNC
private enum MenuState {
    case list
    case highlights
}
#endif

public struct AyahMenuView: View {
    // MARK: Lifecycle

    public init(dataObject: AyahMenuUI.DataObject) {
        self.dataObject = dataObject
    }

    // MARK: Public

    public var body: some View {
        #if QURAN_SYNC
        ScrollView {
            AyahMenuViewList(dataObject: dataObject)
        }
        .preferredContentSizeMatchesScrollView()
        #else
        switch state {
        case .list:
            ScrollView {
                AyahMenuViewList(dataObject: dataObject) {
                    withAnimation(NoorAnimation.standard) {
                        state = .highlights
                    }
                }
            }
            .preferredContentSizeMatchesScrollView()
            .transition(.opacity)
        case .highlights:
            ScrollView {
                NoteCircles(selectedColor: existingHighlightedColor, tapped: dataObject.actions.highlight)
                    .padding()
            }
            .preferredContentSizeMatchesScrollView()
            .transition(.scale(scale: 2).combined(with: .opacity))
        }
        #endif
    }

    // MARK: Internal

    let dataObject: AyahMenuUI.DataObject

    // MARK: Private

    #if !QURAN_SYNC
    @State private var state: MenuState = .list

    private var existingHighlightedColor: HighlightColor? {
        switch dataObject.state {
        case .highlighted, .noted:
            return dataObject.highlightingColor
        case .noHighlight:
            return nil
        }
    }
    #endif
}

private struct AyahMenuViewList: View {
    // MARK: Internal

    let dataObject: AyahMenuUI.DataObject
    #if !QURAN_SYNC
    let showHighlights: AsyncAction
    #endif

    var noteDeleteText: String {
        switch dataObject.state {
        case .noHighlight:
            return "-"
        case .highlighted:
            return l("ayah.menu.delete-highlight")
        case .noted:
            return l("ayah.menu.delete-note")
        }
    }

    var editNote: some View {
        #if QURAN_SYNC
        AyahMenuRow(title: dataObject.notesTitle, action: dataObject.actions.addNote) {
            noteIcon
        }
        #else
        AyahMenuRow(title: l("ayah.menu.edit-note"), action: dataObject.actions.addNote) {
            noteIcon
        }
        #endif
    }

    var addNote: some View {
        AyahMenuRow(title: l("ayah.menu.add-note"), action: dataObject.actions.addNote) {
            noteIcon
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            AyahMenuTiles(tiles: tiles)
                .padding(.horizontal, Self.contentHorizontalPadding)
                .padding(.vertical, tilesVerticalPadding)
            NoorMenuGroupSeparator()
            annotations
        }
        .frame(maxWidth: Self.width)
    }

    // MARK: Private

    /// The menu's width, or the popover's when it offers less, like on narrow screens at large text sizes.
    private static let width = 320.0

    /// Insets the tiles and the reading bookmark button, which line up. Fixed, like the menu's width, so large text
    /// sizes keep the width for the tiles.
    private static let contentHorizontalPadding = 12.0

    @ScaledMetric private var tilesVerticalPadding = 12.0

    #if QURAN_SYNC
    @ScaledMetric private var colorsVerticalPadding = 4.0
    @ScaledMetric private var readingBookmarkVerticalPadding = 6.0
    #endif

    /// Play, Repeat, Translation (except in the translation view, which already shows it), and Share.
    private var tiles: [AyahMenuTile] {
        var tiles = [
            AyahMenuTile(
                title: l("audio.play"),
                image: .play,
                accessibilityValue: dataObject.playSubtitle,
                action: dataObject.actions.play
            ),
            AyahMenuTile(
                title: l("ayah.menu.repeat"),
                image: .repeatRange,
                accessibilityValue: dataObject.repeatSubtitle,
                action: dataObject.actions.repeatVerses
            ),
        ]
        if !dataObject.isTranslationView {
            tiles.append(AyahMenuTile(
                title: l("ayah.menu.translation"),
                image: .translation,
                action: dataObject.actions.showTranslation
            ))
        }
        tiles.append(AyahMenuTile(title: l("ayah.menu.share"), image: .share, action: dataObject.actions.share))
        return tiles
    }

    @ViewBuilder private var annotations: some View {
        #if QURAN_SYNC
        NoteCircles(
            selectedColor: dataObject.selectedHighlightColor,
            style: .menuRow,
            tapped: dataObject.actions.highlight,
            remove: dataObject.isHighlighted ? dataObject.actions.removeHighlight : nil
        )
        .padding(.horizontal)
        .padding(.vertical, colorsVerticalPadding)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(l("ayah.menu.highlight"))
        AyahMenuReadingBookmarkButton(
            state: dataObject.readingBookmarkState,
            toggle: dataObject.actions.toggleReadingBookmark,
            showAll: dataObject.actions.showReadingBookmarkMenu
        )
        .padding(.horizontal, Self.contentHorizontalPadding)
        .padding(.vertical, readingBookmarkVerticalPadding)
        AyahMenuRow(title: l("ayah.menu.save-to-collection"), action: dataObject.actions.bookmark) {
            if dataObject.isInCollection {
                NoorSystemImage.starFilled.image
            } else {
                NoorSystemImage.star.image
            }
        }
        #else
        if dataObject.state == .noHighlight {
            AyahMenuRow(
                title: l("ayah.menu.highlight"),
                action: {
                    await dataObject.actions.highlight(dataObject.highlightingColor)
                }
            ) {
                IconCircle(color: dataObject.highlightingColor)
            }
        }
        AyahMenuRow(
            title: l("ayah.menu.highlight"),
            subtitle: .text(l("ayah.menu.highlight-select-color")),
            action: showHighlights
        ) {
            HighlightPaletteIcon()
        }
        #endif

        switch dataObject.state {
        case .noHighlight, .highlighted:
            addNote
        case .noted:
            editNote
        }

        #if !QURAN_SYNC
        if dataObject.state != .noHighlight {
            AyahMenuRow(
                title: noteDeleteText,
                isDestructive: true,
                action: dataObject.actions.deleteNote
            ) {
                NoorSystemImage.delete.image
            }
        }
        #endif
    }

    private var noteIcon: some View {
        #if QURAN_SYNC
        NoorSystemImage.notes.image
        #else
        NoorSystemImage.notes.image
            .foregroundColor(dataObject.highlightingColor.color)
        #endif
    }
}

#if !QURAN_SYNC
private struct IconCircle: View {
    @ScaledMetric private var minLength = 20.0

    let color: HighlightColor

    var body: some View {
        ColoredCircle(color: color.color, selected: false, minLength: minLength)
    }
}
#endif

#if QURAN_SYNC
private let previewActions = AyahMenuUI.Actions(
    play: {},
    repeatVerses: {},
    highlight: { _ in },
    removeHighlight: {},
    bookmark: {},
    addNote: {},
    deleteNote: {},
    showTranslation: {},
    share: {},
    toggleReadingBookmark: {},
    showReadingBookmarkMenu: {}
)
#else
private let previewActions = AyahMenuUI.Actions(
    play: {},
    repeatVerses: {},
    highlight: { _ in },
    addNote: {},
    deleteNote: {},
    showTranslation: {},
    share: {}
)
#endif

#Preview("Noted") {
    VStack {
        Spacer()
        AyahMenuView(dataObject: previewDataObject(
            highlightingColor: .green,
            state: .noted,
            isTranslationView: false
        ))
        Spacer()
    }
    .frame(width: 320, height: 470)
    .background(.regularMaterial)
}

#Preview("Highlighted · Dark") {
    VStack {
        Spacer()
        AyahMenuView(dataObject: previewDataObject(
            highlightingColor: .pink,
            state: .highlighted,
            isTranslationView: true
        ))
        Spacer()
    }
    .frame(width: 320, height: 470)
    .background(.regularMaterial)
    .colorScheme(.dark)
}

#Preview("No Highlight · XXXL") {
    VStack {
        Spacer()
        AyahMenuView(dataObject: previewDataObject(
            highlightingColor: .green,
            state: .noHighlight,
            isTranslationView: true
        ))
        Spacer()
    }
    .frame(width: 320, height: 470)
    .background(.regularMaterial)
    .environment(\.sizeCategory, .extraExtraExtraLarge)
}

private func previewDataObject(
    highlightingColor: HighlightColor,
    state: AyahMenuUI.NoteState,
    isTranslationView: Bool
) -> AyahMenuUI.DataObject {
    #if QURAN_SYNC
    return AyahMenuUI.DataObject(
        state: state,
        notesTitle: "Notes (3)",
        isInCollection: state == .noted,
        selectedHighlightColor: state == .noted ? highlightingColor : nil,
        isHighlighted: state != .noHighlight,
        playSubtitle: "To the end of Juz'",
        repeatSubtitle: "selected verses",
        actions: previewActions,
        isTranslationView: isTranslationView,
        readingBookmarkState: .available(.init(
            slot: .teal,
            title: "Set here",
            name: nil,
            location: .unplaced,
            showsNewBadge: true
        ))
    )
    #else
    return AyahMenuUI.DataObject(
        highlightingColor: highlightingColor,
        state: state,
        playSubtitle: "To the end of Juz'",
        repeatSubtitle: "selected verses",
        actions: previewActions,
        isTranslationView: isTranslationView
    )
    #endif
}
