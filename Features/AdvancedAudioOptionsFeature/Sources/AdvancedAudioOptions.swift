//
//  AdvancedAudioOptions.swift
//  Quran
//
//  Created by Afifi, Mohamed on 4/8/19.
//  Copyright © 2019 Quran.com. All rights reserved.
//

import QueuePlayer
import QuranAudio
import QuranKit

public struct AdvancedAudioOptions: Equatable {
    // MARK: Lifecycle

    public init(reciter: Reciter, start: AyahNumber, end: AyahNumber, verseRuns: Runs, listRuns: Runs, verseDelay: VerseDelay = .none, repetitionDelay: RepetitionDelay = .oneSecond) {
        self.reciter = reciter
        self.start = start
        self.end = end
        self.verseRuns = verseRuns
        self.listRuns = listRuns
        self.verseDelay = verseDelay
        self.repetitionDelay = repetitionDelay
    }

    // MARK: Public

    public var reciter: Reciter
    public var start: AyahNumber
    public var end: AyahNumber
    public var verseRuns: Runs
    public var listRuns: Runs
    public var verseDelay: VerseDelay
    public var repetitionDelay: RepetitionDelay
}
