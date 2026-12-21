#if QURAN_SYNC
//
//  MobileSyncAyahHighlightService.swift
//

import Foundation
import MobileCore
import QuranAnnotations
import QuranKit
import Utilities

public struct MobileSyncAyahHighlightService {
    // MARK: Lifecycle

    public init(quranDataService: MobileSyncDataService) {
        self.quranDataService = quranDataService
    }

    // MARK: Public

    public func highlightsSequence(quran: Quran) -> AnyAsyncSequence<[AyahNumber: HighlightColor]> {
        let sequence = highlightedAyahsSequence(quran: quran)
            .map { highlights in
                highlights.reduce(into: [AyahNumber: HighlightColor]()) { result, highlight in
                    result[highlight.ayah] = highlight.color
                }
            }
        return .init(sequence)
    }

    /// Emits every highlight, with when it last changed, after each change.
    public func highlightedAyahsSequence(quran: Quran) -> AnyAsyncSequence<[HighlightedAyah]> {
        let sequence = quranDataService.highlightsSequence()
            .map { highlights in
                highlights.compactMap { highlight in
                    AyahNumber(quran: quran, sura: highlight.sura, ayah: highlight.ayah).map { ayah in
                        HighlightedAyah(ayah: ayah, color: HighlightColor(highlight.color), lastUpdated: highlight.lastUpdated)
                    }
                }
            }
        return .init(sequence)
    }

    public func setHighlight(_ color: HighlightColor, for ayahs: [AyahNumber]) async throws {
        for ayah in ayahs {
            _ = try await quranDataService.setAyahHighlight(
                sura: ayah.sura.suraNumber,
                ayah: ayah.ayah,
                color: color.mobileSyncColor
            )
        }
    }

    public func removeHighlight(for ayahs: [AyahNumber]) async throws {
        for ayah in ayahs {
            _ = try await quranDataService.deleteAyahHighlight(
                sura: ayah.sura.suraNumber,
                ayah: ayah.ayah
            )
        }
    }

    /// Removes every highlight in `color`, in one write; other colors stay.
    public func removeAllHighlights(_ color: HighlightColor) async throws {
        try await quranDataService.deleteAyahHighlights(color: color.mobileSyncColor)
    }

    // MARK: Private

    private let quranDataService: MobileSyncDataService
}

private extension HighlightColor {
    init(_ color: MobileSyncHighlightColor) {
        switch color {
        case .blue: self = .blue
        case .pink: self = .pink
        case .green: self = .green
        case .yellow: self = .yellow
        case .purple: self = .purple
        }
    }

    var mobileSyncColor: MobileSyncHighlightColor {
        switch self {
        case .blue: .blue
        case .pink: .pink
        case .green: .green
        case .yellow: .yellow
        case .purple: .purple
        }
    }
}
#endif
