#if QURAN_SYNC
import Preferences

/// Whether the reading bookmark toasts have already explained saving and moving on this device.
public struct ReadingBookmarkExplanationPreferences {
    // MARK: Lifecycle

    private init() {}

    // MARK: Public

    public static let shared = ReadingBookmarkExplanationPreferences()

    @Preference(hasExplainedSaveKey)
    public var hasExplainedSave: Bool

    @Preference(hasExplainedMoveKey)
    public var hasExplainedMove: Bool

    // MARK: Private

    private static let hasExplainedSaveKey = PreferenceKey<Bool>(
        key: "com.quran.reading-bookmarks.save-explained",
        defaultValue: false
    )

    private static let hasExplainedMoveKey = PreferenceKey<Bool>(
        key: "com.quran.reading-bookmarks.move-explained",
        defaultValue: false
    )
}
#endif
