//
//  NoorLinkedText.swift
//

import SwiftUI

/// A link that ends a line of text, such as "Learn more" after a footer.
public struct NoorTextLink {
    // MARK: Lifecycle

    public init(_ title: String, action: @escaping @MainActor () -> Void) {
        self.title = title
        self.action = action
    }

    // MARK: Internal

    let title: String
    let action: @MainActor () -> Void
}

/// A line of text that ends with a link, such as a footer that ends with "Learn more".
///
/// The whole line is the button, so the link is as easy to tap as the line is long. Only the link's words take
/// the app tint; the rest keeps the font and color the line is given, like a `Text`.
public struct NoorLinkedText: View {
    // MARK: Lifecycle

    public init(_ text: String, link: NoorTextLink) {
        self.text = text
        self.link = link
    }

    // MARK: Public

    public var body: some View {
        Button(action: link.action) {
            Self.line(text, linkTitle: link.title)
        }
        .buttonStyle(.plain)
    }

    // MARK: Internal

    /// The sentence, a space, then the link in the app tint.
    static func line(_ text: String, linkTitle: String) -> Text {
        Text(text) + Text(verbatim: " ") + Text(linkTitle).foregroundColor(.accentColor)
    }

    // MARK: Private

    private let text: String
    private let link: NoorTextLink
}

#Preview {
    VStack(alignment: .leading, spacing: 24) {
        NoorLinkedText(
            "Saved from your page bookmarks. Each page is now its first ayah.",
            link: NoorTextLink("What changed") {}
        )
        .font(.footnote)
        .foregroundStyle(Color.secondaryLabel)

        NoorLinkedText("Can't find a reciter?", link: NoorTextLink("Learn more") {})
            .font(.footnote)
            .foregroundStyle(Color.secondaryLabel)
    }
    .padding()
}
