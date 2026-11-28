//
//  QuranSuraName.swift
//
//
//  Created by Mohamed Afifi on 2024-02-10.
//

import QuranKit
import QuranText
import SwiftUI

public struct QuranSuraName: View {
    @ScaledMetric var bottomPadding = 5
    @ScaledMetric var topPadding = 10

    let sura: Sura
    let besmAllah: QuranText
    let quranFont: QuranFont
    let besmAllahFontSize: FontSize

    public init(sura: Sura, besmAllah: QuranText, quranFont: QuranFont, besmAllahFontSize: FontSize) {
        self.sura = sura
        self.besmAllah = besmAllah
        self.quranFont = quranFont
        self.besmAllahFontSize = besmAllahFontSize
    }

    public var body: some View {
        VStack {
            NoorImage.suraHeader.image.resizable()
                .aspectRatio(contentMode: .fit)
                .overlay {
                    QuranSuraBannerName(sura: sura)
                }
            QuranTextView(besmAllah, quranFont: quranFont)
                .readerDynamicTypeSize(besmAllahFontSize)
        }
        .padding(.bottom, bottomPadding)
        .padding(.top, topPadding)
        .readableInsetsPadding(.horizontal)
    }
}

/// The sura name inside the banner frame.
struct QuranSuraBannerName: View {
    let sura: Sura

    var body: some View {
        let name: MultipartText = "\(sura: sura, nameStyle: .decorated)"
        name.view(ofSize: .title3, alignment: .center, allowsWrapping: false)
            .lineLimit(1)
            .minimumScaleFactor(0.3)
            // The frame follows the page width, not the text, so the name stops growing where the page header does.
            .dynamicTypeSize(...ContentDimension.maximumPageChromeTextSize)
    }
}
