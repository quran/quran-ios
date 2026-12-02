#if QURAN_SYNC
import Foundation
import QuranAnnotations

extension PlacedReadingBookmark {
    /// A bookmark for previews and tests, identified by its slot.
    static func preview(_ slot: ReadingBookmarkSlot, at placement: Placement, name: String? = nil) -> Self {
        PlacedReadingBookmark(id: "\(slot)", slot: slot, placement: placement, modifiedOn: .distantPast, name: name)
    }
}
#endif
