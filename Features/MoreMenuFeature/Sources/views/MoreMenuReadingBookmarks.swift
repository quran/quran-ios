#if QURAN_SYNC
//
//  MoreMenuReadingBookmarks.swift
//

import Localization
import NoorUI
import SwiftUI

/// The More menu's row for the list of every reading bookmark.
struct MoreMenuReadingBookmarks: View {
    // MARK: Internal

    var body: some View {
        HStack {
            Image(uiImage: ReadingBookmarkIcon.stack)
                .resizable()
                .scaledToFit()
                .frame(width: iconSize, height: iconSize)
                .accessibilityHidden(true)
            NoorListItem(
                title: .text(l("bookmarks.reading.title")),
                accessory: .disclosureIndicator
            )
        }
        .padding()
    }

    // MARK: Private

    @ScaledMetric private var iconSize = 24.0
}

#Preview {
    MoreMenuReadingBookmarks()
}
#endif
