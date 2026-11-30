//
//  AudioEnd+Localization.swift
//
//
//  Created by Mohamed Afifi on 2023-06-11.
//

import Localization
import QuranAudio

extension AudioEnd {
    /// The Play up to menu's choices, in the order every Play up to menu lists them.
    public static let playUpToChoices: [AudioEnd] = [.page, .quarter, .hizb, .juz, .sura, .quran]

    public var name: String {
        switch self {
        case .juz:
            return l("audio.play-up-to.juz")
        case .sura:
            return l("surah")
        case .page:
            return l("audio.play-up-to.page")
        case .quran:
            return l("quran_alquran")
        case .quarter:
            return l("audio.play-up-to.quarter")
        case .hizb:
            return l("audio.play-up-to.hizb")
        }
    }
}
