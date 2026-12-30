//
//  HelpTopic.swift
//

/// A page of the help center. The raw value is the page's id: the end of its address, and the name of its
/// file in `Help/content/topics`. A test keeps this list and that folder the same.
public enum HelpTopic: String, CaseIterable, Sendable {
    case appCrashes = "app-crashes"
    case appIcon = "app-icon"
    case appLanguage = "app-language"
    case audioDownloads = "audio-downloads"
    case audioOptions = "audio-options"
    case audioWontPlay = "audio-wont-play"
    case ayahLinks = "ayah-links"
    case ayahMenu = "ayah-menu"
    case bookmarkHighlightCollectionOrNote = "bookmark-highlight-collection-or-note"
    case bookmarksIn3_1 = "bookmarks-in-3-1"
    case buttonsOnAPage = "buttons-on-a-page"
    case cannotSignIn = "cannot-sign-in"
    case chooseMushaf = "choose-mushaf"
    case chooseReciter = "choose-reciter"
    case collections
    case contactUs = "contact-us"
    case continueReading = "continue-reading"
    case deleteAccount = "delete-account"
    case dimOtherAyahs = "dim-other-ayahs"
    case goToSurahPageOrAyah = "go-to-surah-page-or-ayah"
    case highlight
    case howFarRecitationPlays = "how-far-recitation-plays"
    case listenToEnglishTranslation = "listen-to-english-translation"
    case manageCollections = "manage-collections"
    case manageReadingBookmarks = "manage-reading-bookmarks"
    case manageTranslations = "manage-translations"
    case missingOption = "missing-option"
    case moreReadingBookmarks = "more-reading-bookmarks"
    case newPhone = "new-phone"
    case notEnoughStorage = "not-enough-storage"
    case notSyncing = "not-syncing"
    case notes
    case notesIn3_1 = "notes-in-3-1"
    case oneAyahTranslation = "one-ayah-translation"
    case oneOrTwoPages = "one-or-two-pages"
    case pageWontLoad = "page-wont-load"
    case playFromAyah = "play-from-ayah"
    case playRecitation = "play-recitation"
    case readingBookmark = "reading-bookmark"
    case recitationSpeed = "recitation-speed"
    case repeatAyahs = "repeat-ayahs"
    case reportMistake = "report-mistake"
    case requestReciterOrTranslation = "request-reciter-or-translation"
    case search
    case sendLogs = "send-logs"
    case shareAyah = "share-ayah"
    case signIn = "sign-in"
    case signOut = "sign-out"
    case streamAudio = "stream-audio"
    case textSize = "text-size"
    case themes
    case translation
    case whatSyncs = "what-syncs"
    case wordByWord = "word-by-word"
}
