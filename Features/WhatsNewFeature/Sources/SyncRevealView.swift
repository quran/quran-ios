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
/// It looks the same whatever the app accent or appearance. In landscape on iPhone the orbit sits
/// beside the column.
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
    /// Caps each side margin's share of narrow screens.
    private static let largestSideMarginShare: CGFloat = 0.115
    /// The orbit and gaps shrink across these heights so iPhone SE shows through Not Now unscrolled.
    private static let tighteningHeights: ClosedRange<CGFloat> = 640 ... 740
    private static let smallestTightening: CGFloat = 0.6

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Environment(\.layoutDirection) private var layoutDirection

    // Spacing scales with .largeTitle so accessibility sizes give the room to the text.
    @ScaledMetric(relativeTo: .body) private var sideMargin = 44.0
    /// The least gap to the top and bottom screen edges.
    @ScaledMetric(relativeTo: .largeTitle) private var edgeMargin = 16.0
    @ScaledMetric(relativeTo: .largeTitle) private var blockSpacing = 42.0
    @ScaledMetric(relativeTo: .largeTitle) private var signInSpacing = 22.0
    @ScaledMetric(relativeTo: .largeTitle) private var benefitsSpacing = 22.0
    @ScaledMetric(relativeTo: .body) private var benefitTextSpacing = 3.0
    @ScaledMetric(relativeTo: .subheadline) private var chipSpacing = 6.0
    @ScaledMetric(relativeTo: .title) private var titleTopPadding = 10.0
    /// A comfortable line length on iPad.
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
    /// Half the one-line height, so a wrapped chip stays gently rounded.
    @ScaledMetric(relativeTo: .subheadline) private var chipCornerRadius = 12.0
    @ScaledMetric(relativeTo: .footnote) private var notNowHorizontalPadding = 16.0
    /// Not Now's visual height; its tap target is at least 44.
    @ScaledMetric(relativeTo: .footnote) private var notNowHeight = 32.0

    /// Measured after the first layout, so turning true flashes the scroll indicators.
    @State private var overflows = false

    // MARK: Layout

    /// Spare height opens the top margin and the gap above the actions a little; the rest stays below.
    private func stacked(_ size: CGSize, safeArea: EdgeInsets) -> some View {
        let margin = sideMargin(screenWidth: size.width)
        let columnWidth = max(0, min(size.width - 2 * margin, contentMaxWidth))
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
            // Safe-area insets are margin enough; edges without one (a folded Duo's top) get `edgeMargin`.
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

    /// Fits `content` on the screen, or scrolls it from the top when it's taller.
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

    /// The design's margin, capped on narrow screens; accessibility sizes give the room to the text.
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

    /// What signing in brings.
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

    /// The symbol is part of the title's text, so a long title wraps under it at every size.
    private func benefit(systemImage: NoorSystemImage, title: String, subtitle: String) -> some View {
        let symbol = Text(systemImage.image)
            .font(.system(size: benefitSymbolSize))
            .foregroundColor(TextColor.symbol)
        let titleText = Text(verbatim: title)
        // Interpolations are isolated, so the literal's direction mark keeps the symbol leading.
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
        // One VoiceOver element, without the symbol's name.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(subtitle)
    }

    // MARK: Actions

    /// The sign-in button may reach `buttonOverhang` past each column side so long titles fit one line.
    private func actions(buttonOverhang: CGFloat = 0, spacing: CGFloat) -> some View {
        VStack(spacing: spacing) {
            Button(action: onSignIn) {
                // Quran ID Green, since the reveal is always dark.
                QuranIDButtonLabel()
            }
            .buttonStyle(.quranID)
            // Centers the pill, which otherwise clamps to zero width when narrower than both overhangs.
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

    /// "Quran.com" in gold, where the translation keeps it.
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

/// The design's line height: `spacing` between lines and half of it above and below.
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
