import Foundation
import Localization
import MobileCore
import NoorUI
import SwiftUI
import UIx

@MainActor
struct QuranComAccountCard: View {
    @ScaledMetric private var profileAvatarSize = 56.0
    @ScaledMetric private var statusIconSize = 22.0
    @ScaledMetric private var reviewCornerRadius = 14.0
    @ScaledMetric private var buttonHorizontalPadding = 14.0
    @ScaledMetric private var buttonVerticalPadding = 8.0
    @ScaledMetric private var cardCornerRadius = 20.0
    @ScaledMetric private var cardPadding = 16.0
    @ScaledMetric private var headerSpacing = 12.0
    @ScaledMetric private var rowVerticalPadding = 14.0
    @ScaledMetric private var entrySpacing = 12.0
    @ScaledMetric private var entryVerticalPadding = 24.0
    @ScaledMetric private var signInTopPadding = 4.0
    @ScaledMetric private var footnoteVerticalPadding = 12.0
    @ScaledMetric private var footnoteLinkSpacing = 6.0

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let accountState: QuranComAccountState
    let status: SyncStatusSummary
    let openAccountAction: Action
    let syncNowAction: Action
    let signInAction: AsyncAction
    /// Opens the help page about signing in, from the signed-out card.
    let learnAboutSignInAction: Action

    var body: some View {
        Group {
            switch accountState {
            case .unknown:
                placeholderContent
            case .signedOut:
                unauthenticatedContent
            case .signedIn(let user):
                authenticatedContent(profile: AccountProfile(user))
            }
        }
        .background(Color.secondarySystemGroupedBackground)
        .clipShape(RoundedRectangle(cornerRadius: cardCornerRadius, style: .continuous))
    }

    /// The signed-in layout, redacted, until MobileSync has read the stored session, so a signed-in user never
    /// sees the sign-in card first.
    private var placeholderContent: some View {
        // A name and an email line, like a typical profile; redacted, so the text never shows.
        let text = l("setting.quran_account.signed_in")
        return authenticatedContent(profile: AccountProfile(MobileSyncUser(id: "", name: text, email: text)))
            .redacted(reason: .placeholder)
            .allowsHitTesting(false)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(l("accessibility.loading"))
    }

    /// Quran Foundation's entry card for Quran ID, in the system fonts.
    private var unauthenticatedContent: some View {
        VStack(spacing: 0) {
            VStack(spacing: entrySpacing) {
                Text(l("quran_id.entry.title"))
                    .font(.system(.title, design: .serif))
                    .foregroundStyle(Color.label)
                    .accessibilityAddTraits(.isHeader)

                Text(l("quran_id.entry.subtitle"))
                    .font(.body)
                    .foregroundStyle(Color.label)

                AsyncButton(tapPolicy: .ignoreWhileRunning, action: signInAction) { isRunning in
                    QuranIDButtonLabel(isInProgress: isRunning)
                }
                .buttonStyle(.quranID)
                .padding(.top, signInTopPadding)
            }
            .padding(.horizontal, cardPadding)
            .padding(.vertical, entryVerticalPadding)

            Divider()

            VStack(spacing: footnoteLinkSpacing) {
                Text(l("quran_id.footnote"))
                    .font(.footnote)
                    .foregroundStyle(Color.secondaryLabel)

                // For someone who hesitates: what a Quran ID is, and what happens to what is on the device.
                QuietLinkButton(l("link.learn-more"), font: .footnote, action: learnAboutSignInAction)
            }
            .padding(.horizontal, cardPadding)
            .padding(.vertical, footnoteVerticalPadding)
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity)
    }

    /// Each row pads its own content, so a pressed row highlights edge to edge across the card.
    private func authenticatedContent(profile: AccountProfile) -> some View {
        VStack(spacing: 0) {
            Button(action: openAccountAction) {
                Group {
                    // At accessibility sizes the avatar and chevron leave the name too narrow, so it goes below them.
                    if dynamicTypeSize.isAccessibilitySize {
                        VStack(alignment: .leading, spacing: headerSpacing) {
                            HStack(spacing: headerSpacing) {
                                AccountAvatar(profile: profile, length: min(profileAvatarSize, maxAccessibilityAvatarSize))
                                Spacer(minLength: 0)
                                chevron
                            }
                            profileText(profile)
                        }
                    } else {
                        HStack(spacing: headerSpacing) {
                            AccountAvatar(profile: profile, length: profileAvatarSize)
                            profileText(profile)
                            Spacer(minLength: 0)
                            chevron
                        }
                    }
                }
                .padding(cardPadding)
                .contentShape(Rectangle())
            }
            .buttonStyle(BackgroundHighlightingStyle())
            .accessibilityElement(children: .combine)
            .accessibilityHint(l("sync.account.title"))

            Divider()
                .padding(.horizontal, cardPadding)

            statusRow

            if status.hasHeldItems {
                reviewHeldItems
                    .padding(.horizontal, cardPadding)
                    .padding(.bottom, cardPadding)
            }
        }
    }

    /// The largest the avatar grows at accessibility sizes, so it doesn't take the card's height from the text.
    private let maxAccessibilityAvatarSize = 88.0

    private func profileText(_ profile: AccountProfile) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(profile.name ?? profile.email ?? l("setting.quran_account.signed_in"))
                .font(.headline)
                .foregroundStyle(Color.label)

            if profile.name != nil, let email = profile.email {
                Text(email)
                    .font(.subheadline)
                    .foregroundStyle(Color.secondaryLabel)
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
            }
        }
    }

    /// Opens Account & Sync from anywhere on the row except the Sync now capsule. The navigation button sits
    /// behind the row and the row's text ignores hit testing, so taps fall through to it, while the capsule,
    /// drawn on top, keeps its own taps and never highlights the row, even while it's disabled.
    private var statusRow: some View {
        Group {
            // At accessibility sizes the icon, capsule, and chevron leave the status too narrow, so it stacks.
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: headerSpacing) {
                    HStack(spacing: headerSpacing) {
                        statusIcon
                        Spacer(minLength: 0)
                        chevron
                            .allowsHitTesting(false)
                    }
                    statusText
                    syncNowButton
                }
            } else {
                HStack(spacing: headerSpacing) {
                    statusIcon
                    statusText
                    syncNowButton
                    chevron
                        .allowsHitTesting(false)
                }
            }
        }
        .padding(.horizontal, cardPadding)
        .padding(.top, rowVerticalPadding)
        .padding(.bottom, status.hasHeldItems ? rowVerticalPadding : cardPadding)
        .background {
            Button(action: openAccountAction) {
                Color.clear
                    .contentShape(Rectangle())
            }
            .buttonStyle(BackgroundHighlightingStyle())
            .accessibilityHidden(true)
        }
    }

    @ViewBuilder private var statusIcon: some View {
        if let icon = status.icon {
            SyncStatusIcon(icon: icon)
                .font(.title3)
                .frame(width: statusIconSize, height: statusIconSize)
                .allowsHitTesting(false)
        }
    }

    private var statusText: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(status.title)
                .font(.body)
                .foregroundStyle(titleColor)
            Text(status.detail)
                .font(.footnote)
                .foregroundStyle(Color.secondaryLabel)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .allowsHitTesting(false)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityHint(l("sync.account.title"))
        .accessibilityAction { openAccountAction() }
    }

    private var syncNowButton: some View {
        Button(action: syncNowAction) {
            Text(status.button.title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.accentColor)
                .padding(.horizontal, buttonHorizontalPadding)
                .padding(.vertical, buttonVerticalPadding)
                .background(Color.accentColor.opacity(0.1), in: Capsule())
        }
        .buttonStyle(.plain)
        .disabled(!status.button.isEnabled)
        .background {
            // Outside the disabled scope, so a tap on the disabled capsule stops here instead of opening the row.
            if !status.button.isEnabled {
                Color.clear
                    .contentShape(Capsule())
                    .onTapGesture {}
                    .accessibilityHidden(true)
            }
        }
        .opacity(status.button.isEnabled ? 1 : 0.45)
    }

    private var chevron: some View {
        NoorSystemImage.disclosure.image
            .font(.footnote.weight(.semibold))
            .foregroundStyle(Color.tertiaryLabel)
            .flipsForRightToLeftLayoutDirection(true)
            .accessibilityHidden(true)
    }

    private var reviewHeldItems: some View {
        Button(action: openAccountAction) {
            HStack {
                Text(l("sync.held.review"))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.caution)
                Spacer(minLength: 0)
                NoorSystemImage.disclosure.image
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.caution)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, headerSpacing)
            .padding(.vertical, rowVerticalPadding)
            .background(Color.cautionBackground, in: RoundedRectangle(cornerRadius: reviewCornerRadius, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var titleColor: Color {
        switch status.tone {
        case .normal: Color.label
        case .failure: Color.red
        case .caution: Color.caution
        }
    }
}

#Preview("Restoring") {
    List {
        QuranComAccountCard(
            accountState: .unknown,
            status: SyncStatusSummary(SyncActivity(), style: .card),
            openAccountAction: {},
            syncNowAction: {},
            signInAction: {},
            learnAboutSignInAction: {}
        )
        .listRowInsets(.zero)
        .listRowBackground(Color.clear)
    }
    .listStyle(.insetGrouped)
}

#Preview("Signed out") {
    List {
        QuranComAccountCard(
            accountState: .signedOut,
            status: SyncStatusSummary(SyncActivity(), style: .card),
            openAccountAction: {},
            syncNowAction: {},
            signInAction: {},
            learnAboutSignInAction: {}
        )
        .listRowInsets(.zero)
        .listRowBackground(Color.clear)
    }
    .listStyle(.insetGrouped)
}

#Preview("Signed in") {
    List {
        QuranComAccountCard(
            accountState: .signedIn(.init(id: "1", name: "Aisha Rahman", email: "aisha.rahman@example.com")),
            status: SyncStatusSummary(SyncActivity(status: .succeeded(at: Date().addingTimeInterval(-120))), style: .card),
            openAccountAction: {},
            syncNowAction: {},
            signInAction: {},
            learnAboutSignInAction: {}
        )
        .listRowInsets(.zero)
        .listRowBackground(Color.clear)
    }
    .listStyle(.insetGrouped)
}
