//
//  ToastView.swift
//
//
//  Created by Mohamed Afifi on 2026-11-07.
//

import Localization
import SwiftUI
import UIx

struct ToastView: View {
    // MARK: Internal

    let toast: Toast
    let dismiss: () -> Void
    /// Dismisses for VoiceOver's dismiss actions, which count as the user dismissing the toast.
    let userDismiss: () -> Void
    /// Tells whether VoiceOver's focus is on the toast, as it moves on or off it.
    let voiceOverFocusChange: (Bool) -> Void

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                // The text gets the full width; the action moves under it.
                VStack(alignment: .trailing, spacing: contentSpacing) {
                    iconAndText
                    if let action = toast.action {
                        actionButton(action)
                    }
                }
            } else {
                HStack(spacing: contentSpacing) {
                    iconAndText
                    if let action = toast.action {
                        actionButton(action)
                            .fixedSize()
                    }
                }
            }
        }
        .padding()
        .frame(maxWidth: maxWidth)
        .toastBackground()
        .padding(.horizontal)
        .onChange(of: voiceOverFocus) { voiceOverFocusChange($0 != nil) }
    }

    // MARK: Private

    private enum VoiceOverFocus: Hashable {
        case text
        case action
    }

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @AccessibilityFocusState private var voiceOverFocus: VoiceOverFocus?

    @ScaledMetric(relativeTo: .subheadline) private var actionHorizontalPadding = 14.0
    @ScaledMetric(relativeTo: .subheadline) private var actionVerticalPadding = 7.0
    @ScaledMetric private var contentSpacing = 12.0
    /// The same as the audio banner's, which stops growing at accessibility 2.
    @ScaledMetric private var maxWidth = 500
    @ScaledMetric(relativeTo: .title3) private var iconSlotWidth = 30.0
    @ScaledMetric private var titleSpacing = 2.0

    private var iconAndText: some View {
        HStack(spacing: contentSpacing) {
            if let icon = toast.icon {
                iconImage(icon)
            }

            VStack(alignment: .leading, spacing: titleSpacing) {
                toast.message.view(ofSize: .subheadline)
                    .semiboldWeight()
                    .foregroundColor(.label)
                if let subtitle = toast.subtitle {
                    subtitle.view(ofSize: .footnote)
                        .foregroundColor(.secondaryLabel)
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityFocused($voiceOverFocus, equals: .text)
            .dismissibleWithVoiceOver(userDismiss)

            Spacer(minLength: 0)
        }
    }

    private func iconImage(_ icon: Toast.Icon) -> some View {
        icon.systemImage.image
            .font(.title3.weight(.semibold))
            .foregroundStyle(icon.color ?? Color.label)
            .frame(width: iconSlotWidth)
            .accessibilityHidden(true)
    }

    private func actionButton(_ action: ToastAction) -> some View {
        Button {
            action.handler()
            dismiss()
        } label: {
            actionLabel(action)
        }
        .toastActionStyle(action.appearance)
        .accessibilityFocused($voiceOverFocus, equals: .action)
        .dismissibleWithVoiceOver(userDismiss)
    }

    @ViewBuilder
    private func actionLabel(_ action: ToastAction) -> some View {
        switch action.appearance {
        case .accent:
            Text(action.title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.onAccent)
                .padding(.horizontal, actionHorizontalPadding)
                .padding(.vertical, actionVerticalPadding)
                .background(Color.accentColor, in: Capsule())
        case .quranID:
            QuranIDButtonLabel(action.title, size: .compact)
        }
    }
}

private extension View {
    @ViewBuilder
    func toastActionStyle(_ appearance: ToastAction.Appearance) -> some View {
        switch appearance {
        case .accent: buttonStyle(.plain)
        case .quranID: buttonStyle(.quranID)
        }
    }

    /// `MultipartText` sets each part's font, so the weight is applied on top of it,
    /// which needs iOS 16.
    @ViewBuilder
    func semiboldWeight() -> some View {
        if #available(iOS 16.0, *) {
            fontWeight(.semibold)
        } else {
            self
        }
    }

    /// VoiceOver can't swipe the toast down, so its escape gesture and a Close action dismiss it.
    func dismissibleWithVoiceOver(_ dismiss: @escaping () -> Void) -> some View {
        accessibilityAction(.escape, dismiss)
            .accessibilityAction(named: l("button.close"), dismiss)
    }

    @ViewBuilder
    func toastBackground() -> some View {
        let cornerRadius: CGFloat = 28
        let shadowOffset: CGFloat = 6
        let shadowRadius: CGFloat = 16
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        // Matches the audio banner's version check: glassEffect can fail at runtime on iOS 26.0.
        if #available(iOS 26.1, *) {
            // Tinted because plain glass is as white as the page in light mode.
            glassEffect(.regular.tint(Color.gray.opacity(0.12)), in: shape)
        } else {
            background(
                shape
                    .fill(.regularMaterial)
                    .shadow(color: .black.opacity(0.15), radius: shadowRadius, y: shadowOffset)
            )
        }
    }
}

#Preview {
    VStack(spacing: 16) {
        Spacer()
        ToastView(toast: Toast("Bookmark removed"), dismiss: {}, userDismiss: {}, voiceOverFocusChange: { _ in })
        ToastView(
            toast: Toast(
                "Moved bookmark to page 42",
                icon: Toast.Icon(.bookmark, color: .red),
                action: ToastAction(title: "Undo", handler: {})
            ),
            dismiss: {},
            userDismiss: {},
            voiceOverFocusChange: { _ in }
        )
        ToastView(
            toast: Toast(
                "Playing",
                subtitle: "Al-Fatihah 1 to Al-Fatihah 7",
                icon: Toast.Icon(.play),
                action: ToastAction(title: "Modify", handler: {})
            ),
            dismiss: {},
            userDismiss: {},
            voiceOverFocusChange: { _ in }
        )
        ToastView(
            toast: Toast(
                "Note saved",
                subtitle: "Sign in to see it on Quran.com and all your devices.",
                icon: Toast.Icon(.checkmark),
                action: ToastAction(title: "Sign In", appearance: .quranID, handler: {})
            ),
            dismiss: {},
            userDismiss: {},
            voiceOverFocusChange: { _ in }
        )
        ToastView(
            toast: Toast(
                "Sync is on",
                subtitle: "Your bookmarks and notes stay up to date on every device.",
                icon: Toast.Icon(.cloud)
            ),
            dismiss: {},
            userDismiss: {},
            voiceOverFocusChange: { _ in }
        )
        Spacer()
    }
    .background(LinearGradient(colors: [.orange, .teal], startPoint: .top, endPoint: .bottom))
}
