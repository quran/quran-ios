//
//  AyahMenuView.swift
//  Quran
//
//  Created by Afifi, Mohamed on 7/10/21.
//  Copyright © 2021 Quran.com. All rights reserved.
//

import Localization
import QuranAnnotations
import QuranKit
import SwiftUI
import UIx

public struct AyahMenuView: View {
    // MARK: Lifecycle

    public init(dataObject: AyahMenuUI.DataObject) {
        self.dataObject = dataObject
    }

    // MARK: Public

    public var body: some View {
        ScrollView {
            AyahMenuViewList(dataObject: dataObject)
        }
        .preferredContentSizeMatchesScrollView()
    }

    /// The size that shows the whole menu, known before it's on screen.
    @MainActor public var contentSize: CGSize {
        UIHostingController(rootView: AyahMenuViewList(dataObject: dataObject))
            .sizeThatFits(in: CGSize(width: AyahMenuViewList.width, height: .greatestFiniteMagnitude))
    }

    // MARK: Internal

    let dataObject: AyahMenuUI.DataObject
}

private struct AyahMenuViewList: View {
    // MARK: Internal

    /// The menu's width, or the popover's when it offers less.
    static let width = 320.0

    let dataObject: AyahMenuUI.DataObject

    var editNote: some View {
        AyahMenuRow(title: dataObject.notesTitle, action: dataObject.actions.addNote) {
            noteIcon
        }
    }

    var addNote: some View {
        AyahMenuRow(title: l("ayah.menu.add-note"), action: dataObject.actions.addNote) {
            noteIcon
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            title
            AyahMenuTiles(tiles: dataObject.tiles)
                .padding(.horizontal, Self.contentHorizontalPadding)
                .padding(.vertical, tilesVerticalPadding)
            NoorMenuGroupSeparator()
            annotations
        }
        .frame(maxWidth: Self.width)
    }

    // MARK: Private

    /// Shared so the tiles, highlight colors, and reading bookmark button line up. Fixed, so large text sizes keep the
    /// width for the tiles.
    private static let contentHorizontalPadding = 12.0

    @ScaledMetric private var tilesVerticalPadding = 12.0

    @ScaledMetric private var colorsVerticalPadding = 4.0
    @ScaledMetric private var readingBookmarkVerticalPadding = 6.0

    private var title: some View {
        dataObject.title.view(ofSize: .body, alignment: .center, wrapsWideReferences: true)
            .semibold()
            .frame(maxWidth: .infinity)
            .padding(.horizontal, Self.contentHorizontalPadding)
            .padding(.top, tilesVerticalPadding)
            .accessibilityAddTraits(.isHeader)
    }

    @ViewBuilder private var annotations: some View {
        NoteCircles(
            selectedColor: dataObject.selectedHighlightColor,
            tapped: dataObject.actions.highlight,
            remove: dataObject.isHighlighted ? dataObject.actions.removeHighlight : nil
        )
        .padding(.horizontal, Self.contentHorizontalPadding)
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

        switch dataObject.state {
        case .noHighlight:
            addNote
        case .noted:
            editNote
        }
    }

    private var noteIcon: some View {
        NoorSystemImage.notes.image
    }
}

private extension View {
    @ViewBuilder
    func semibold() -> some View {
        if #available(iOS 16.0, *) {
            fontWeight(.semibold)
        } else {
            self
        }
    }
}

extension AyahMenuUI.DataObject {
    /// Leaves out Translation in the translation view, which already shows it.
    var tiles: [AyahMenuTile] {
        var tiles = [
            AyahMenuTile(
                title: l("audio.play"),
                image: .play,
                accessibilityValue: playSubtitle,
                action: actions.play
            ),
            AyahMenuTile(
                title: l("ayah.menu.repeat"),
                image: .repeatRange,
                accessibilityValue: repeatSubtitle,
                action: actions.repeatVerses
            ),
        ]
        if !isTranslationView {
            tiles.append(AyahMenuTile(title: l("ayah.menu.translation"), image: .translation, action: actions.showTranslation))
        }
        tiles.append(AyahMenuTile(title: l("ayah.menu.share-tile"), image: .share, action: actions.share))
        return tiles
    }
}

private let previewActions = AyahMenuUI.Actions(
    play: {},
    repeatVerses: {},
    highlight: { _ in },
    removeHighlight: {},
    bookmark: {},
    addNote: {},
    showTranslation: {},
    share: {},
    toggleReadingBookmark: {},
    showReadingBookmarkMenu: {}
)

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
            state: .noHighlight,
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
            highlightingColor: nil,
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
    highlightingColor: HighlightColor?,
    state: AyahMenuUI.NoteState,
    isTranslationView: Bool
) -> AyahMenuUI.DataObject {
    let ayahs = Quran.hafsMadani1405.suras[1].verses
    return AyahMenuUI.DataObject(
        title: "\(ayahRange: ayahs[16] ... ayahs[17])",
        state: state,
        notesTitle: "Notes (3)",
        isInCollection: state == .noted,
        selectedHighlightColor: highlightingColor,
        isHighlighted: highlightingColor != nil,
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
}
