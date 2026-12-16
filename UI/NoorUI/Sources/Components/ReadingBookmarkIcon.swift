//
//  ReadingBookmarkIcon.swift
//

import SwiftUI

public struct ReadingBookmarkIcon: View {
    // MARK: Lifecycle

    public init(style: Style) {
        self.style = style
    }

    // MARK: Public

    public enum Style {
        case outline
        case filled
    }

    public var body: some View {
        style.systemImage.image
            .font(.system(size: symbolPointSize))
            .frame(width: size, height: size)
    }

    // MARK: Private

    private let style: Style
    private static let defaultSymbolPointSize: CGFloat = 17
    private static let defaultSize: CGFloat = 24
    @ScaledMetric private var symbolPointSize = defaultSymbolPointSize
    @ScaledMetric private var size = defaultSize
}

extension ReadingBookmarkIcon.Style {
    var systemImage: NoorSystemImage {
        switch self {
        case .outline: .bookmarkOutline
        case .filled: .bookmark
        }
    }
}

#Preview {
    HStack {
        ReadingBookmarkIcon(style: .outline)
        ReadingBookmarkIcon(style: .filled)
            .foregroundColor(.accentColor)
    }
}
