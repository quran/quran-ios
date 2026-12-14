#if QURAN_SYNC
//
//  MoreMenuReadingBookmarks.swift
//

import Localization
import NoorUI
import QuranAnnotations
import SwiftUI

/// The More menu's row for the list of every reading bookmark, with each slot's ribbon.
struct MoreMenuReadingBookmarks: View {
    let placedSlots: Set<ReadingBookmarkSlot>

    var body: some View {
        HStack {
            HStack(spacing: 0) {
                ForEach(ReadingBookmarkSlot.allCases, id: \.self) { slot in
                    ReadingBookmarkIcon(style: placedSlots.contains(slot) ? .filled : .outline)
                        .foregroundColor(slot.swiftUIColor)
                }
            }
            // Three ribbons stop growing at large text sizes, so the title keeps its room.
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
            .accessibilityHidden(true)
            NoorListItem(
                title: .text(l("bookmarks.reading.title")),
                accessory: .disclosureIndicator
            )
        }
        .padding()
    }
}

#Preview {
    MoreMenuReadingBookmarks(placedSlots: [.teal, .red])
}
#endif
