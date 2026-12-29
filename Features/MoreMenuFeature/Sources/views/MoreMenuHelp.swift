//
//  MoreMenuHelp.swift
//

import Localization
import NoorUI
import SwiftUI
import UIx

/// The menu's last row, which opens the help page about the page it was opened on.
struct MoreMenuHelp: View {
    let open: () -> Void

    var body: some View {
        Button(action: open) {
            // Like Themes & Settings above it, which also opens a sheet.
            NoorListItem(title: .text(l("help.title")), accessory: .disclosureIndicator)
                .padding()
                .contentShape(Rectangle())
        }
        .buttonStyle(BackgroundHighlightingStyle())
    }
}

/// The line at the end of Themes & Settings when its size rows are hidden, as in Arabic view. People open the
/// sheet to make the text bigger, so it says where the size rows are.
struct ThemeSettingsTextSizeHint: View {
    let learnMore: () -> Void

    var body: some View {
        NoorLinkedText(
            lFormat("menu.theme_settings.text-size-hint", l("menu.translation")),
            link: NoorTextLink(l("link.learn-more"), action: learnMore)
        )
        .font(.footnote)
        .foregroundStyle(Color.secondaryLabel)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
