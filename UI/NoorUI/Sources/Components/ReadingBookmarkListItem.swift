//
//  ReadingBookmarkListItem.swift
//

import Localization
import QuranAnnotations
import QuranLocalization
import SwiftUI

/// A reading bookmark's list row: its name, its place and when it was last set, or that it isn't set.
@MainActor
public struct ReadingBookmarkListItem: View {
    // MARK: Lifecycle

    /// - Parameter action: Nil when something around the row handles its taps.
    public init(bookmark: ReadingBookmark, action: NoorListItem.TapAction? = nil) {
        self.bookmark = bookmark
        self.action = action
    }

    // MARK: Public

    public var body: some View {
        NoorListItem(
            image: .init(bookmark.place == nil ? .bookmarkOutline : .bookmark, color: bookmark.slot.swiftUIColor),
            title: title,
            subtitle: .init(text: subtitle, location: .bottom),
            accessory: .disclosureIndicator,
            action: action
        )
    }

    // MARK: Internal

    /// A named bookmark shows its name, and its location moves to the subtitle. One with neither goes by its color.
    var title: MultipartText {
        if bookmark.name == nil, let place = bookmark.place {
            return place.title
        }
        return .text(bookmark.displayName)
    }

    /// Every bookmark shows its page once: a page bookmark's location already names it.
    var subtitle: MultipartText {
        guard let place = bookmark.place else {
            return .text(l("bookmarks.reading.not-placed"))
        }
        let timeAgo = bookmark.modifiedOn.timeAgo()
        switch (place, bookmark.name) {
        case (.page, nil):
            return .text(timeAgo)
        case (.page, _):
            return "\(place.title) · \(timeAgo)"
        case (.ayah(let ayah), nil):
            return "\(ayah.page.localizedName) · \(timeAgo)"
        case (.ayah(let ayah), _):
            return "\(place.title) · \(ayah.page.localizedName) · \(timeAgo)"
        }
    }

    // MARK: Private

    private let bookmark: ReadingBookmark
    private let action: NoorListItem.TapAction?
}

#Preview {
    List {
        ReadingBookmarkListItem(bookmark: ReadingBookmark(id: "teal", slot: .teal, place: nil, modifiedOn: .distantPast))
        ReadingBookmarkListItem(
            bookmark: ReadingBookmark(id: "red", slot: .red, place: nil, modifiedOn: .distantPast, name: "Khatmah")
        )
    }
}
