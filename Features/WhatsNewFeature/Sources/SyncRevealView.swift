//
//  SyncRevealView.swift
//
//
//  Created by Mohamed Afifi on 2026-11-11.
//

import Localization
import NoorUI
import SwiftUI
import UIKit
import UIx

/// Tells people updating from 3.0 that sync moved from iCloud to Quran ID, on the "Nightfall" sky.
///
/// It looks the same whatever the app accent or appearance. One top-aligned column holds the orbit,
/// the headline, the benefits and the sign-in actions, and scrolls when it's taller than the screen.
/// In landscape on iPhone the orbit sits beside the column.
@MainActor
struct SyncRevealView: View {
    // MARK: Internal

    let onSignIn: () -> Void
    let onNotNow: () -> Void

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                // The night the app icon reveal ends on.
                LinearGradient(
                    colors: [Palette.nightTop, Palette.nightMiddle, Palette.nightBottom],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea()

                if verticalSizeClass == .compact, geometry.size.width > geometry.size.height {
                    sideBySide(geometry.size)
                } else {
                    stacked(geometry.size, safeArea: geometry.safeAreaInsets)
                }
            }
        }
        .environment(\.colorScheme, .dark)
    }

    // MARK: Private

    private typealias Palette = NightfallPalette

    private enum TextColor {
        static let chip = Color.white.opacity(0.92)
        static let symbol = Color.white.opacity(0.92)
        static let benefitDetail = Color.white.opacity(0.5)
        static let caption = Color.white.opacity(0.58)
        static let captionLink = Palette.gold.opacity(0.95)
        static let footnote = Color.white.opacity(0.52)
    }

    /// The smallest comfortable tap target.
    private static let minimumTapLength: CGFloat = 44
    /// The default `.padding()` length.
    private static let defaultPadding: CGFloat = 16
    /// The most of the screen width each side margin takes, so narrow windows keep their text.
    private static let largestSideMarginShare: CGFloat = 0.115
    /// Viewport heights over which the stacked orbit and gaps shrink to `smallestTightening` of their
    /// size, so short screens such as iPhone SE show the actions through Not Now without scrolling.
    private static let tighteningHeights: ClosedRange<CGFloat> = 640 ... 740
    private static let smallestTightening: CGFloat = 0.6

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Environment(\.layoutDirection) private var layoutDirection

    // Spacing, which grows with .largeTitle so accessibility sizes give the room to the text.
    @ScaledMetric(relativeTo: .body) private var sideMargin = 44.0
    /// The least room between the column and the top or bottom screen edge.
    @ScaledMetric(relativeTo: .largeTitle) private var edgeMargin = 16.0
    @ScaledMetric(relativeTo: .largeTitle) private var blockSpacing = 42.0
    @ScaledMetric(relativeTo: .largeTitle) private var signInSpacing = 22.0
    @ScaledMetric(relativeTo: .largeTitle) private var benefitsSpacing = 22.0
    @ScaledMetric(relativeTo: .body) private var benefitTextSpacing = 3.0
    @ScaledMetric(relativeTo: .subheadline) private var chipSpacing = 6.0
    @ScaledMetric(relativeTo: .title) private var titleTopPadding = 10.0
    /// A comfortable line length on iPad that widens with the text.
    @ScaledMetric(relativeTo: .body) private var contentMaxWidth = 440.0

    // Type
    @ScaledMetric(relativeTo: .title) private var titleSize = 30.0
    /// Gives the headline the design's 46-point line height.
    @ScaledMetric(relativeTo: .title) private var titleLineSpacing = 10.0
    @ScaledMetric(relativeTo: .title3) private var benefitTitleSize = 18.0
    /// Draws the symbols within the design's 16-point icon boxes.
    @ScaledMetric(relativeTo: .title3) private var benefitSymbolSize = 14.0
    @ScaledMetric(relativeTo: .subheadline) private var benefitDetailSize = 14.0
    @ScaledMetric(relativeTo: .subheadline) private var benefitDetailLineSpacing = 5.0
    @ScaledMetric(relativeTo: .subheadline) private var chipTextSize = 14.0
    @ScaledMetric(relativeTo: .caption) private var captionSize = 12.0
    @ScaledMetric(relativeTo: .caption) private var captionLineSpacing = 6.0
    @ScaledMetric(relativeTo: .footnote) private var notNowSize = 13.0

    // Controls
    @ScaledMetric(relativeTo: .subheadline) private var chipHorizontalPadding = 14.0
    @ScaledMetric(relativeTo: .subheadline) private var chipVerticalPadding = 3.0
    /// Half the one-line chip's height, so it's a capsule that rounds off gently once it wraps.
    @ScaledMetric(relativeTo: .subheadline) private var chipCornerRadius = 12.0
    @ScaledMetric(relativeTo: .footnote) private var notNowHorizontalPadding = 16.0
    /// How tall Not Now looks; its tap target is at least 44.
    @ScaledMetric(relativeTo: .footnote) private var notNowHeight = 32.0

    /// Whether the column is taller than its viewport, measured after the first layout so the
    /// change flashes the scroll indicators.
    @State private var overflows = false

    // MARK: Layout

    /// The column at the top of the screen, with the actions in it. Spare height on tall phones opens
    /// the top margin and the gap above the actions a little, and the rest stays below the column.
    private func stacked(_ size: CGSize, safeArea: EdgeInsets) -> some View {
        let margin = sideMargin(screenWidth: size.width)
        let columnWidth = min(size.width - 2 * margin, contentMaxWidth)
        // The sign-in button can use the screen width inside the default padding.
        let buttonOverhang = max(0, (size.width - 2 * Self.defaultPadding - columnWidth) / 2)
        return scrolling { viewportHeight in
            let tightening = tightening(viewportHeight: viewportHeight)
            let spacing = blockSpacing * tightening
            VStack(spacing: 0) {
                Spacer(minLength: 0)
                    .frame(maxHeight: spacing / 2)
                VStack(spacing: spacing) {
                    orbit(fitting: CGSize(width: columnWidth, height: SyncRevealOrbit.size.height * tightening))
                    header
                    VStack(spacing: 0) {
                        benefits
                        Spacer(minLength: 0)
                            .frame(maxHeight: spacing)
                    }
                    actions(buttonOverhang: buttonOverhang, spacing: signInSpacing * tightening)
                }
                Spacer(minLength: 0)
            }
            .frame(maxWidth: columnWidth)
            // The status bar's and home indicator's insets are margin enough; where they're missing,
            // such as the top of a folded iPhone Duo, the screen edge keeps a minimum margin.
            .padding(.top, max(0, edgeMargin - safeArea.top))
            .padding(.bottom, max(0, edgeMargin - safeArea.bottom))
            .onSizeChange { overflows = $0.height > viewportHeight }
        }
    }

    private func sideBySide(_ size: CGSize) -> some View {
        HStack(spacing: 0) {
            orbit(fitting: CGSize(width: size.width / 2 - 2 * Self.defaultPadding, height: size.height))
                .frame(maxWidth: .infinity)

            scrolling { viewportHeight in
                VStack(spacing: blockSpacing) {
                    header
                    benefits
                    actions(spacing: signInSpacing)
                }
                .padding()
                .onSizeChange { overflows = $0.height > viewportHeight }
            }
            .frame(maxWidth: contentMaxWidth)
        }
    }

    /// Lays `content` out on the screen, where its spacers share the spare height, or scrolls it from
    /// the top when it's taller than the screen.
    private func scrolling(@ViewBuilder _ content: @escaping (CGFloat) -> some View) -> some View {
        GeometryReader { viewport in
            let height = viewport.size.height
            if #available(iOS 16.0, *) {
                ViewThatFits(in: .vertical) {
                    content(height)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    scrollView(height: height, content: content)
                }
            } else {
                scrollView(height: height, content: content)
            }
        }
    }

    private func scrollView(height: CGFloat, @ViewBuilder content: (CGFloat) -> some View) -> some View {
        ScrollView {
            content(height)
                .frame(maxWidth: .infinity, minHeight: height, alignment: .top)
        }
        .modifier(NightfallScrollBehavior(flashesIndicators: overflows))
    }

    /// 1 on tall viewports, down to `smallestTightening` on the shortest.
    private func tightening(viewportHeight: CGFloat) -> CGFloat {
        let heights = Self.tighteningHeights
        let progress = (viewportHeight - heights.lowerBound) / (heights.upperBound - heights.lowerBound)
        return Self.smallestTightening + (1 - Self.smallestTightening) * min(1, max(0, progress))
    }

    /// The design's margin, which grows with the text, within a share of narrow screens. At
    /// accessibility sizes the text takes the room instead.
    private func sideMargin(screenWidth: CGFloat) -> CGFloat {
        if dynamicTypeSize.isAccessibilitySize {
            return Self.defaultPadding
        }
        return min(sideMargin, screenWidth * Self.largestSideMarginShare)
    }

    /// The orbit at its design size, or smaller to fit `space`.
    private func orbit(fitting space: CGSize) -> some View {
        let full = SyncRevealOrbit.size
        let scale = max(0, min(1, space.width / full.width, space.height / full.height))
        return SyncRevealOrbit()
            .scaleEffect(scale)
            .frame(width: full.width * scale, height: full.height * scale)
    }

    // MARK: Copy

    private var header: some View {
        VStack(spacing: chipSpacing) {
            chip

            Text(l("new.sync_reveal.title"))
                .font(.system(size: titleSize))
                .modifier(LineHeight(spacing: titleLineSpacing))
                .foregroundStyle(Palette.gold)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, titleTopPadding)
                .accessibilityAddTraits(.isHeader)
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    /// "Moving from iCloud to Quran ID", in a thin outline.
    private var chip: some View {
        let shape = RoundedRectangle(cornerRadius: chipCornerRadius, style: .continuous)
        return Text(l("new.sync_reveal.chip"))
            .font(.system(size: chipTextSize))
            .foregroundStyle(TextColor.chip)
            .multilineTextAlignment(.center)
            .padding(.horizontal, chipHorizontalPadding)
            .padding(.vertical, chipVerticalPadding)
            .overlay(shape.strokeBorder(Color.white.opacity(0.25), lineWidth: 1))
    }

    /// What signing in brings, as leading-aligned rows.
    private var benefits: some View {
        VStack(alignment: .leading, spacing: benefitsSpacing) {
            benefit(
                systemImage: .bookmarkOutline,
                title: l("new.sync_reveal.every_device.title"),
                subtitle: l("new.sync_reveal.every_device.subtitle")
            )
            benefit(
                systemImage: .study,
                title: l("new.sync_reveal.go_deeper.title"),
                subtitle: l("new.sync_reveal.go_deeper.subtitle")
            )
        }
        .multilineTextAlignment(.leading)
        .frame(maxWidth: .infinity, alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)
    }

    /// A small symbol leading the title, with the detail under both. The symbol is part of the title's
    /// text, so a long title wraps under it and the detail lines up with it at every size.
    private func benefit(systemImage: NoorSystemImage, title: String, subtitle: String) -> some View {
        let symbol = Text(systemImage.image)
            .font(.system(size: benefitSymbolSize))
            .foregroundColor(TextColor.symbol)
        let titleText = Text(verbatim: title)
        // Interpolated values are isolated, so the symbol and title leave the reading direction to the
        // literal's direction mark, which puts the symbol on the leading side in either direction.
        let headline = layoutDirection == .rightToLeft
            ? Text("\u{200F}\(symbol) \(titleText)")
            : Text("\u{200E}\(symbol) \(titleText)")
        return VStack(alignment: .leading, spacing: benefitTextSpacing) {
            headline
                .font(.system(size: benefitTitleSize, weight: .medium))
                .foregroundStyle(Color.white)
            Text(subtitle)
                .font(.system(size: benefitDetailSize))
                .modifier(LineHeight(spacing: benefitDetailLineSpacing))
                .foregroundStyle(TextColor.benefitDetail)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        // Reads the title and its detail as one element, without the symbol's name.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(subtitle)
    }

    // MARK: Actions

    /// The sign-in button may reach `buttonOverhang` past each side of the column, so long titles stay
    /// on one line while the text keeps the column's margins.
    private func actions(buttonOverhang: CGFloat = 0, spacing: CGFloat) -> some View {
        VStack(spacing: spacing) {
            Button(action: onSignIn) {
                // Quran ID Green, since the reveal is always dark.
                QuranIDButtonLabel()
            }
            .buttonStyle(.quranID)
            // Centers the hugging pill in the widened room; without it, a pill narrower than both overhangs
            // clamps the padded width to zero and sits off to the leading side.
            .frame(maxWidth: .infinity)
            .padding(.horizontal, -buttonOverhang)

            Text(quranIDCaption)
                .font(.system(size: captionSize, weight: .light))
                .modifier(LineHeight(spacing: captionLineSpacing))
                .foregroundStyle(TextColor.caption)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)

            notNowButton

            Text(l(Self.footnoteKey))
                .font(.system(size: captionSize, weight: .light))
                .modifier(LineHeight(spacing: captionLineSpacing))
                .foregroundStyle(TextColor.footnote)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    /// Looks `notNowHeight` tall in the column, with a tap target of at least 44 points.
    private var notNowButton: some View {
        let tapHeight = max(Self.minimumTapLength, notNowHeight)
        return Button(action: onNotNow) {
            Text(l("new.sync_reveal.not_now"))
                .font(.system(size: notNowSize, weight: .medium))
                .foregroundStyle(Color.white)
                .multilineTextAlignment(.center)
                .padding(.horizontal, notNowHorizontalPadding)
                .frame(minWidth: Self.minimumTapLength, minHeight: tapHeight)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        // Lays out at the visual height; the tap target spills into the spacing around it.
        .padding(.vertical, -(tapHeight - notNowHeight) / 2)
    }

    /// The Quran ID caption, with "Quran.com" in gold where the translation keeps it.
    private var quranIDCaption: AttributedString {
        var caption = AttributedString(l("quran_id.footnote"))
        if let range = caption.range(of: "Quran.com") {
            caption[range].foregroundColor = TextColor.captionLink
        }
        return caption
    }

    /// Names the device the info stays on.
    private static var footnoteKey: String {
        if ProcessInfo.processInfo.isiOSAppOnMac || ProcessInfo.processInfo.isMacCatalystApp {
            return "new.sync_reveal.footnote.mac"
        }
        switch UIDevice.current.userInterfaceIdiom {
        case .pad: return "new.sync_reveal.footnote.ipad"
        default: return "new.sync_reveal.footnote.iphone"
        }
    }
}

/// A line height like the design's: `spacing` between lines, and half of it above the first line and
/// below the last.
private struct LineHeight: ViewModifier {
    let spacing: CGFloat

    func body(content: Content) -> some View {
        content
            .lineSpacing(spacing)
            .padding(.vertical, spacing / 2)
    }
}

#Preview {
    SyncRevealView(onSignIn: {}, onNotNow: {})
}
