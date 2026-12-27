//
//  ThemeStyleSelector.swift
//  QuranEngine
//
//  Created by Mohamed Afifi on 2025-03-25.
//
import Localization
import SwiftUI

private struct ThemeStyleOptionView: View {
    let themeStyle: ThemeStyle
    let isSelected: Bool
    let action: () -> Void

    @ScaledMetric private var cornerRadius = Dimensions.cornerRadius
    @ScaledMetric private var borderWidth = 3.0

    var body: some View {
        Button {
            if !isSelected {
                action()
            }
        }
        label: {
            VStack {
                Text("نور")
                    .font(.largeTitle)
                    .accessibilityHidden(true)

                Text(themeStyle.localizedName)
                    // Long names shrink at accessibility sizes, where tiles stop widening.
                    .minimumScaleFactor(0.5)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .aspectRatio(1, contentMode: .fit)
            .padding()
            .themedForeground()
            .themedBackground()
            .cornerRadius(cornerRadius)
            .appearanceModeThemeColors()
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius)
                    .stroke(Color.label, lineWidth: isSelected ? borderWidth : 0)
            }
            .shadow(color: .secondaryLabel, radius: 1)
        }
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .environment(\.themeStyle, themeStyle)
    }
}

/// A grid of theme style tiles with no horizontal padding, so its edges line up with the caller's content.
/// Give it horizontal padding: the selected tile's stroke and the tiles' shadow draw a couple of points past the tiles.
public struct ThemeStyleSelector: View {
    @Binding var selectedStyle: ThemeStyle

    public init(selectedStyle: Binding<ThemeStyle>) {
        _selectedStyle = selectedStyle
    }

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private let minimumTileWidth = 100.0
    /// Wider tiles keep the names readable at accessibility sizes, still two to a row on phones.
    private let accessibilityMinimumTileWidth = 160.0

    var columns: [GridItem] {
        let minimum = dynamicTypeSize.isAccessibilitySize ? accessibilityMinimumTileWidth : minimumTileWidth
        return [GridItem(.adaptive(minimum: minimum))]
    }

    let styles = ThemeStyle.styles

    public var body: some View {
        LazyVGrid(columns: columns) {
            ForEach(styles, id: \.self) { style in
                ThemeStyleOptionView(
                    themeStyle: style,
                    isSelected: selectedStyle == style
                ) { selectedStyle = style }
            }
        }
        .padding(.vertical)
    }
}

private extension ThemeStyle {
    var localizedName: String {
        switch self {
        case .paper:
            return l("theme.style.paper")
        case .calm:
            return l("theme.style.calm")
        case .focus:
            return l("theme.style.focus")
        case .original:
            return l("theme.style.original")
        case .quiet:
            return l("theme.style.quiet")
        }
    }
}

#Preview {
    struct Container: View {
        @State var selectedStyle: ThemeStyle = .focus

        var body: some View {
            VStack {
                ThemeStyleSelector(selectedStyle: $selectedStyle)
                    .padding()
            }
        }
    }
    return Container()
}
