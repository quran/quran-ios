import NoorFont
import QuranAnnotations
import QuranKit
import SwiftUI
import UIx

@MainActor
public struct ContinueReadingBookmarkRow: View {
    public init(bookmark: PlacedReadingBookmark, action: @escaping () -> Void) {
        self.bookmark = bookmark
        self.action = action
    }

    private let bookmark: PlacedReadingBookmark
    private let action: () -> Void

    public var body: some View {
        Button(action: action) {
            ReadingBookmarkListItem(bookmark: ReadingBookmark(bookmark))
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
                .contentShape(Rectangle())
        }
        .buttonStyle(BackgroundHighlightingStyle())
        .listRowInsets(EdgeInsets())
        .accessibilityIdentifier("home.readingBookmark.\(bookmark.slot)")
    }
}

// MARK: - Previews

@MainActor
private struct ContinueReadingBookmarkRowPreview: View {
    init(place: ReadingBookmarkPlace, slot: ReadingBookmarkSlot = .orange, name: String? = nil) {
        bookmark = PlacedReadingBookmark(
            id: "preview", slot: slot, place: place,
            modifiedOn: Date(timeIntervalSinceNow: -36000), name: name
        )
        if UIFont(name: "icomoon", size: 20) == nil {
            FontName.registerFonts()
        }
    }

    private let bookmark: PlacedReadingBookmark

    var body: some View {
        Section {
            ContinueReadingBookmarkRow(bookmark: bookmark, action: {})
        }
    }
}

#Preview {
    List {
        ContinueReadingBookmarkRowPreview(place: .ayah(Quran.hafsMadani1405.suras[0].verses[5]))
            .environment(\.locale, Locale(identifier: "en"))

        ContinueReadingBookmarkRowPreview(place: .page(Quran.hafsMadani1405.pages[22]), slot: .teal)
            .environment(\.locale, Locale(identifier: "en"))

        ContinueReadingBookmarkRowPreview(place: .page(Quran.hafsMadani1405.pages[574]), slot: .teal)
            .environment(\.locale, Locale(identifier: "en"))

        ContinueReadingBookmarkRowPreview(place: .page(Quran.hafsMadani1405.pages[2]), slot: .red, name: "Khatmah")
            .environment(\.locale, Locale(identifier: "en"))

        ContinueReadingBookmarkRowPreview(place: .ayah(Quran.hafsMadani1405.suras[17].verses[9]), name: "Hifz")
            .environment(\.locale, Locale(identifier: "en"))

        ContinueReadingBookmarkRowPreview(place: .ayah(Quran.hafsMadani1405.suras[35].verses[57]), slot: .red)
            .environment(\.locale, Locale(identifier: "ar"))
            .environment(\.layoutDirection, .rightToLeft)

        ContinueReadingBookmarkRowPreview(place: .page(Quran.hafsMadani1405.pages[22]), slot: .teal)
            .environment(\.locale, Locale(identifier: "ar"))
            .environment(\.layoutDirection, .rightToLeft)

        ContinueReadingBookmarkRowPreview(place: .ayah(Quran.hafsMadani1405.suras[62].verses[0]))
            .environment(\.locale, Locale(identifier: "en"))
            .environment(\.dynamicTypeSize, .accessibility3)

        ContinueReadingBookmarkRowPreview(place: .page(Quran.hafsMadani1405.pages[548]), slot: .teal)
            .environment(\.locale, Locale(identifier: "en"))
            .environment(\.dynamicTypeSize, .accessibility3)
    }
}
