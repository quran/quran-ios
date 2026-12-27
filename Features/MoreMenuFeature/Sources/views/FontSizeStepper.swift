//
//  FontSizeStepper.swift
//  QuranEngine
//
//  Created by Mohamed Afifi on 2025-03-27.
//

import Localization
import NoorUI
import QuranText
import SwiftUI
import VLogging

struct FontSizeStepper: View {
    // MARK: Internal

    /// The text the stepper changes, such as "Quran Size", which starts each button's VoiceOver label.
    let label: String
    /// The reader adds the in-app size to the system text size, so some steps change nothing on screen.
    @Binding var fontSize: FontSize
    let range = Array(FontSize.allCases.sorted().reversed())

    @ScaledMetric var cornerRadius = Dimensions.cornerRadius
    @ScaledMetric var defaultSpacing = 5
    @ScaledMetric var dotsSpacing = 8

    var body: some View {
        VStack(spacing: defaultSpacing) {
            HStack(spacing: 0) {
                // Decrease button (smaller A)
                stepperButton(accessibilityLabel: l("menu.fontSize.smaller")) {
                    guard let smaller else {
                        logger.error("FontSizeStepper: Cannot decrease font size beyond \(fontSize).")
                        return
                    }
                    fontSize = smaller
                }
                .font(.body)
                .disabled(smaller == nil)

                Divider()
                    .padding(.vertical, defaultSpacing)

                // Increase button (larger A)
                stepperButton(accessibilityLabel: l("menu.fontSize.larger")) {
                    guard let larger else {
                        logger.error("FontSizeStepper: Cannot increase font size beyond \(fontSize).")
                        return
                    }
                    fontSize = larger
                }
                .font(.title2)
                .disabled(larger == nil)
            }
            .background(
                RoundedRectangle(cornerRadius: cornerRadius)
                    .fill(Color.systemGray5)
            )
            .fixedSize(horizontal: false, vertical: true)
            .overlay(alignment: .bottom) {
                HStack(spacing: dotsSpacing) {
                    ForEach(range.indices, id: \.self) { stepIndex in
                        Circle()
                            .fill(stepIndex <= currentSizeIndex ? Color.label : .tertiaryLabel)
                            .frame(width: defaultSpacing, height: defaultSpacing)
                    }
                }
                .opacity(showDots ? 1 : 0)
                .animation(NoorAnimation.standard, value: showDots)
                .onSizeChange { dotsSize = $0 }
                .offset(y: dotsOffset)
            }
        }
        .onDisappear {
            hideTimer?.invalidate()
            hideTimer = nil
        }
    }

    /// The nearest size in `direction` (-1 smaller, 1 larger) that changes the displayed text, if any.
    /// Sizes that clamp to the same displayed size at `systemSize` are skipped, so no tap is a dead tap.
    static func nextSize(from fontSize: FontSize, direction: Int, systemSize: DynamicTypeSize) -> FontSize? {
        let range = Array(FontSize.allCases.sorted().reversed())
        guard let index = range.firstIndex(of: fontSize) else {
            return nil
        }
        let candidates = direction < 0 ? Array(range[..<index].reversed()) : Array(range[(index + 1)...])
        let displayed = fontSize.dynamicTypeSize(relativeTo: systemSize)
        return candidates.first { $0.dynamicTypeSize(relativeTo: systemSize) != displayed }
    }

    // MARK: Private

    @Environment(\.dynamicTypeSize) private var systemSize

    private var smaller: FontSize? {
        Self.nextSize(from: fontSize, direction: -1, systemSize: systemSize)
    }

    private var larger: FontSize? {
        Self.nextSize(from: fontSize, direction: 1, systemSize: systemSize)
    }

    @State private var dotsSize: CGSize = .zero

    // Dots visibility
    private let hideDelay = 2.0
    @State private var showDots = false
    @State private var hideTimer: Timer? = nil

    private var currentSizeIndex: Int {
        let index = range.firstIndex(of: fontSize)
        if index == nil {
            logger.error("Couldn't find \(fontSize) in \(range)")
        }
        return index!
    }

    private var dotsOffset: CGFloat {
        dotsSize.height / 2 + dotsSpacing
    }

    @ViewBuilder
    private func stepperButton(accessibilityLabel: String, action: @escaping () -> Void) -> some View {
        Button {
            action()
            showDotsTemporarily()
        } label: {
            Text(l("menu.fontSizeLetter"))
                .padding(.vertical, defaultSpacing)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(MinimumHeightRectangle())
        }
        .tint(.label)
        .accessibilityLabel(label + l("list.separator.comma") + accessibilityLabel)
        .accessibilityValue(lFormat("menu.fontSize.position", currentSizeIndex + 1, range.count))
    }

    /// Shows the dots briefly, then hides them after `hideDelay` seconds.
    private func showDotsTemporarily() {
        showDots = true
        // Invalidate any previous timer
        hideTimer?.invalidate()

        // Start a new one
        hideTimer = Timer.scheduledTimer(withTimeInterval: hideDelay, repeats: false) { _ in
            showDots = false
            hideTimer = nil
        }
    }
}

/// A rectangle at least 44 points high, which reaches past a shorter view so its touch target grows but not its layout.
struct MinimumHeightRectangle: Shape {
    func path(in rect: CGRect) -> Path {
        Path(rect.insetBy(dx: 0, dy: min(0, (rect.height - 44) / 2)))
    }
}

// MARK: - Preview

#Preview {
    struct FontSizeStepper_Previews: View {
        @State var size = FontSize.medium

        var body: some View {
            HStack {
                Text("Quran")
                FontSizeStepper(label: "Quran Size", fontSize: $size)
            }
            .padding()
        }
    }

    return FontSizeStepper_Previews()
}
