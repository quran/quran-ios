import SwiftUI
import UIx

enum AudioControlMetrics {
    static let minimumTapLength: CGFloat = 44

    /// The controls' glyphs grow only a little into accessibility sizes, so they stay in proportion to the bar.
    static let maximumControlTextSize = DynamicTypeSize.accessibility1

    /// The banner's text, like the reciter name, grows a step further to match the glyphs.
    static let maximumBannerTextSize = DynamicTypeSize.accessibility2
}

struct AudioControlLabel<Content: View>: View {
    private let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        content
            .dynamicTypeSize(...AudioControlMetrics.maximumControlTextSize)
            .minimumTouchTarget()
    }
}

struct AudioControlButton: View {
    let image: NoorSystemImage
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            AudioControlLabel {
                image.image
            }
        }
    }
}
