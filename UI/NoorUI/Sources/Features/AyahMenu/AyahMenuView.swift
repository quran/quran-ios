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
            let groups = visibleGroups
            ForEach(groups, id: \.self) { group in
                if group != groups.first {
                    NoorMenuGroupSeparator()
                }
                content(of: group)
            }
        }
        .idealWidthUpToOffered()
    }

    // MARK: Private

    #if QURAN_SYNC
    @ScaledMetric private var colorsVerticalPadding = 4.0
    #endif

    /// Each group is one section of the menu, like the sections of a native menu. The rows sit on the popover
    /// background, with one separator between consecutive visible groups and none inside a group.
    private enum MenuGroup: CaseIterable {
        case playback
        case annotations
        case translation
        case sharing
    }

    private var visibleGroups: [MenuGroup] {
        MenuGroup.allCases.filter { isVisible($0) }
    }

    private func isVisible(_ group: MenuGroup) -> Bool {
        switch group {
        case .playback, .annotations, .sharing: true
        case .translation: !dataObject.isTranslationView
        }
    }

    @ViewBuilder
    private func content(of group: MenuGroup) -> some View {
        switch group {
        case .playback:
            AyahMenuRow(
                title: l("audio.play"),
                subtitle: .text(dataObject.playSubtitle),
                action: dataObject.actions.play
            ) {
                NoorSystemImage.play.image
            }
            AyahMenuRow(
                title: l("ayah.menu.repeat"),
                subtitle: .text(dataObject.repeatSubtitle),
                action: dataObject.actions.repeatVerses
            ) {
                NoorSystemImage.repeatRange.image
            }

        case .annotations:
            annotations

        case .translation:
            AyahMenuRow(title: l("menu.translation"), action: dataObject.actions.showTranslation) {
                NoorSystemImage.translation.image
            }

        case .sharing:
            AyahMenuRow(title: l("ayah.menu.copy"), action: dataObject.actions.copy) {
                NoorSystemImage.copy.image
            }
            AyahMenuRow(title: l("ayah.menu.share"), action: dataObject.actions.share) {
                NoorSystemImage.share.image
            }
        }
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
        AyahMenuReadingBookmarkRow(
            state: dataObject.readingBookmarkState,
            toggle: dataObject.actions.toggleReadingBookmark,
            showAll: dataObject.actions.showReadingBookmarkMenu
        )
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

private extension View {
    /// Takes the content's one-line width, so the popover hugs it, but no more than the width offered, so at
    /// large text sizes the popover keeps to the screen and the text wraps.
    @ViewBuilder
    func idealWidthUpToOffered() -> some View {
        if #available(iOS 16.0, *) {
            IdealWidthUpToOfferedLayout {
                self
            }
        } else {
            fixedSize(horizontal: true, vertical: false)
        }
    }
}

@available(iOS 16.0, *)
private struct IdealWidthUpToOfferedLayout: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let subview = subviews.first else {
            return .zero
        }
        return subview.sizeThatFits(widthCapped(proposal, subview))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let subview = subviews.first else {
            return
        }
        let width = widthCapped(proposal, subview).width
        subview.place(at: bounds.origin, proposal: ProposedViewSize(width: width, height: bounds.height))
    }

    /// Below this shortfall, the offered width is the ideal one: the popover rounds the width it gives the menu to
    /// pixels, and a fraction of a point short would otherwise move a row's subtitle under its title.
    private let roundingTolerance: CGFloat = 1

    private func widthCapped(_ proposal: ProposedViewSize, _ subview: LayoutSubview) -> ProposedViewSize {
        let idealWidth = subview.sizeThatFits(ProposedViewSize(width: nil, height: proposal.height)).width
        let width = proposal.width.map { $0 + roundingTolerance >= idealWidth ? idealWidth : $0 } ?? idealWidth
        return ProposedViewSize(width: width, height: proposal.height)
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
    copy: {},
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
    copy: {},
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
            title: "Set Reading Bookmark Here",
            displayName: "Teal",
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
