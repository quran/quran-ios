//
//  QuranVerseNumber.swift
//
//
//  Created by Mohamed Afifi on 2026-10-08.
//

import Localization
import QuranAnnotations
import QuranKit
import SwiftUI
import UIx

public struct QuranVerseNumber: View {
    @ScaledMetric private var topPadding = 10
    @ScaledMetric(relativeTo: .footnote) private var horizontalPadding = 12
    @ScaledMetric(relativeTo: .footnote) private var verticalPadding = 6
    @ScaledMetric(relativeTo: .footnote) private var spacing = 8
    @ScaledMetric(relativeTo: .footnote) private var dividerHeight = 13

    let verse: AyahNumber

    private let indicators: Set<AyahIndicator>
    private let onTapped: (() -> Void)?

    /// A `nil` `onTapped` shows the capsule as a plain label.
    public init(verse: AyahNumber, indicators: Set<AyahIndicator>, onTapped: (() -> Void)?) {
        self.verse = verse
        self.indicators = indicators
        self.onTapped = onTapped
    }

    public var body: some View {
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, topPadding)
            .readableInsetsPadding(.horizontal)
    }

    @ViewBuilder
    private var content: some View {
        if let onTapped {
            Button(action: onTapped) {
                capsule
                    .minimumTouchTarget()
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("translation-ayah-number-\(verse.sura.suraNumber)-\(verse.ayah)")
        } else {
            capsule
        }
    }

    private var capsule: some View {
        HStack(spacing: spacing) {
            Text(lFormat("translation.text.ayah-number", verse.sura.suraNumber, verse.ayah))
            if !indicators.isEmpty {
                Divider()
                    .frame(height: dividerHeight)
                ForEach(indicators.ordered) { indicator in
                    AyahIndicatorIcon(indicator: indicator)
                }
            }
        }
        .font(.footnote)
        .fixedSize()
        .padding(.horizontal, horizontalPadding)
        .padding(.vertical, verticalPadding)
        .themedSecondaryForeground()
        .themedSecondaryBackground()
        .clipShape(Capsule())
        .accessibilityElement(children: .combine)
    }
}

#Preview("Verse number and indicators") {
    VStack(spacing: 0) {
        let verse = Quran.hafsMadani1405.suras[1].verses[7]
        let bookmarks: Set<AyahIndicator> = [
            .readingBookmark(.init(.teal)),
            .readingBookmark(.init(.orange, name: "Khatmah")),
            .collection,
            .note,
        ]
        ForEach([Set<AyahIndicator>(), [.note], bookmarks], id: \.self) { indicators in
            QuranVerseNumber(
                verse: verse,
                indicators: indicators,
                onTapped: {}
            )
        }
    }
    .padding()
    .themedBackground()
}
