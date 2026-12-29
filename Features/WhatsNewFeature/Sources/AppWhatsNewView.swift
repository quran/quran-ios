//
//  AppWhatsNewView.swift
//  Quran
//

import HelpFeature
import Localization
import NoorUI
import SwiftUI
import UIKit

@MainActor
struct AppWhatsNewView: View {
    @ScaledMetric(relativeTo: .body) private var actionBottomPadding = 20.0
    @ScaledMetric(relativeTo: .body) private var actionCornerRadius = 14.0
    @ScaledMetric(relativeTo: .body) private var actionHorizontalPadding = 23.5
    @ScaledMetric(relativeTo: .body) private var actionTopPadding = 5.0
    @ScaledMetric(relativeTo: .body) private var actionVerticalPadding = 14.0
    @ScaledMetric(relativeTo: .body) private var cardCornerRadius = 22.0
    @ScaledMetric(relativeTo: .body) private var cardSpacing = 18.0
    @ScaledMetric(relativeTo: .body) private var detailSpacing = 12.0
    @ScaledMetric(relativeTo: .body) private var headerSpacing = 14.0
    @ScaledMetric(relativeTo: .body) private var iconCornerRadius = 14.0
    @ScaledMetric(relativeTo: .body) private var iconLength = 48.0

    let items: [WhatsNewItem]
    let openHelp: (HelpTopic) -> Void
    let onContinue: () -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: cardSpacing) {
                ForEach(items.indices, id: \.self) { index in
                    AppWhatsNewCard(
                        item: items[index],
                        openHelp: openHelp,
                        cardCornerRadius: cardCornerRadius,
                        detailSpacing: detailSpacing,
                        headerSpacing: headerSpacing,
                        iconCornerRadius: iconCornerRadius,
                        iconLength: iconLength
                    )
                }
            }
            .frame(maxWidth: 560)
            .padding()
            .frame(maxWidth: .infinity)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            action
        }
        .background(Color(.systemGroupedBackground).ignoresSafeArea())
    }

    private var action: some View {
        Button(action: onContinue) {
            Text(l("new.action"))
                .font(.headline)
                .foregroundStyle(Color.onAccent)
                .frame(maxWidth: .infinity)
                .padding(.vertical, actionVerticalPadding)
                .background(Color.accentColor)
                .clipShape(RoundedRectangle(cornerRadius: actionCornerRadius, style: .continuous))
        }
        .buttonStyle(.plain)
        .padding(.top, actionTopPadding)
        .padding(.horizontal, actionHorizontalPadding)
        .padding(.bottom, actionBottomPadding)
        .background(Color(.systemGroupedBackground))
    }
}

@MainActor
private struct AppWhatsNewCard: View {
    let item: WhatsNewItem
    let openHelp: (HelpTopic) -> Void
    let cardCornerRadius: CGFloat
    let detailSpacing: CGFloat
    let headerSpacing: CGFloat
    let iconCornerRadius: CGFloat
    let iconLength: CGFloat

    var body: some View {
        VStack(alignment: .leading, spacing: headerSpacing) {
            // VoiceOver reads the card as one element, and its button after it.
            content
                .accessibilityElement(children: .combine)

            if let topic = item.helpTopic {
                AccentCapsuleButton(l("button.learn-more")) { openHelp(topic) }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: cardCornerRadius, style: .continuous))
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: headerSpacing) {
            HStack(spacing: headerSpacing) {
                Image(systemName: item.image)
                    .font(.title3.weight(.medium))
                    .foregroundStyle(Color.accentColor)
                    .frame(width: iconLength, height: iconLength)
                    .background(Color.accentColor.opacity(0.12))
                    .clipShape(RoundedRectangle(cornerRadius: iconCornerRadius, style: .continuous))
                    .accessibilityHidden(true)

                Text(item.localizedTitle)
                    .font(.title3.bold())
                    .foregroundStyle(.primary)
            }

            if !item.localizedTags.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(item.localizedTags, id: \.self) { tag in
                        NoorTagView(tag)
                    }
                }
            }

            VStack(alignment: .leading, spacing: detailSpacing) {
                ForEach(item.localizedDetails.indices, id: \.self) { index in
                    detail(item.localizedDetails[index])
                }
            }
        }
    }

    private func detail(_ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: detailSpacing) {
            Text("•")
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)

            Text(text)
                .font(.body)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

@MainActor
final class AppWhatsNewViewController: UIHostingController<AppWhatsNewView> {
    override func viewDidLoad() {
        super.viewDidLoad()
        navigationItem.title = l("new.title")
        navigationItem.largeTitleDisplayMode = .never
    }
}

#Preview {
    AppWhatsNewView(
        items: [
            WhatsNewItem(
                title: "new.audio_upgrades",
                subtitle: "new.audio_upgrades.details",
                image: "speedometer",
                tags: [WhatsNewTag(title: "Optimized", tone: .accent)]
            ),
            WhatsNewItem(
                title: "new.personalization",
                subtitle: "new.personalization.details",
                image: "paintpalette.fill",
                tags: nil
            ),
            WhatsNewItem(
                title: "new.bookmarks_changed",
                subtitle: "new.bookmarks_changed.details",
                image: "bookmark",
                tags: nil,
                help: "bookmarks-in-3-1"
            ),
        ],
        openHelp: { _ in },
        onContinue: {}
    )
}
