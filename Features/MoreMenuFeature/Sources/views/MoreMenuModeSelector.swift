//
//  MoreMenuModeSelector.swift
//
//
//  Created by Afifi, Mohamed on 9/5/21.
//

import Localization
import QuranText
import SwiftUI

struct MoreMenuModeSelector: View {
    @Binding var mode: QuranMode

    var body: some View {
        Picker(l("menu.mode"), selection: $mode) {
            Text(l("menu.arabic"))
                .tag(QuranMode.arabic)
            Text(l("menu.translation"))
                .tag(QuranMode.translation)
        }
        .pickerStyle(SegmentedPickerStyle())
        .controlSize(.large)
        // SwiftUI doesn't give the segmented control the picker's title, so VoiceOver reads it from a container.
        .accessibilityElement(children: .contain)
        .accessibilityLabel(l("menu.mode"))
        .padding(8)
    }
}

struct MoreMenuModeSelector_Previews: PreviewProvider {
    struct Container: View {
        @State var mode: QuranMode

        var body: some View {
            MoreMenuModeSelector(mode: $mode)
        }
    }

    // MARK: Internal

    static var previews: some View {
        VStack(spacing: 0) {
            Container(mode: .arabic)
            Divider()
            Container(mode: .translation)
        }
    }
}
