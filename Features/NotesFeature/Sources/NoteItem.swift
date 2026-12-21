//
//  NoteItem.swift
//  Quran
//
//  Created by Afifi, Mohamed on 11/22/20.
//  Copyright © 2020 Quran.com. All rights reserved.
//

import Foundation
import Localization
import QuranAnnotations
import QuranText

struct NoteItem: Equatable, Identifiable {
    let note: Note
    let quranText: QuranText?

    var id: String {
        note.id
    }

    var noteText: String {
        note.text
    }

    /// The ayahs after the first, such as "(+2 ayat)", or nil for a note on one ayah.
    var additionalVersesText: String? {
        let additional = note.verses.count - 1
        return additional > 0 ? lFormat("notes.verses-count", additional) : nil
    }
}

extension NoteItem: Sendable {}
