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

    @Binding var fontSize: FontSize
    /// Translation text adds the in-app size to the system size, so some steps change nothing on screen.
    var followsSystemSize = false
    let range = Array(FontSize.allCases.sorted().reversed())

    @ScaledMetric var cornerRadius = Dimensions.cornerRadius
    @ScaledMetric var defaultSpacing = 5
    @ScaledMetric var dotsSpacing = 8

    var body: some View {
        VStack(spacing: defaultSpacing) {
            HStack(spacing: 0) {
                // Decrease button (smaller A)
                stepperButton {
                    guard let smaller else {
                        logger.error("FontSizeStepper: Cannot decrease font size beyond \(fontSize).")
                        return
                    }
                    fontSize = smaller
                }
                .font(.body)
                .disabled(smaller == nil)

                Divider()

                // Increase button (larger A)
                stepperButton {
                    guard let larger else {
                        logger.error("FontSizeStepper: Cannot increase font size beyond \(fontSize).")
                        return
                    }
                    fontSize = larger
                }
                .font(.title2)
                .disabled(larger == nil)
            }
            .padding(.vertical, defaultSpacing)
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
    /// With `systemSize`, sizes that clamp to the same displayed size are skipped, so no tap is a dead tap.
    static func nextSize(from fontSize: FontSize, direction: Int, systemSize: DynamicTypeSize?) -> FontSize? {
        let range = Array(FontSize.allCases.sorted().reversed())
        guard let index = range.firstIndex(of: fontSize) else {
            return nil
        }
        let candidates = direction < 0 ? Array(range[..<index].reversed()) : Array(range[(index + 1)...])
        guard let systemSize else {
            return candidates.first
        }
        let displayed = fontSize.dynamicTypeSize(relativeTo: systemSize)
        return candidates.first { $0.dynamicTypeSize(relativeTo: systemSize) != displayed }
    }

    // MARK: Private

    @Environment(\.dynamicTypeSize) private var systemSize

    private var smaller: FontSize? {
        Self.nextSize(from: fontSize, direction: -1, systemSize: followsSystemSize ? systemSize : nil)
    }

    private var larger: FontSize? {
        Self.nextSize(from: fontSize, direction: 1, systemSize: followsSystemSize ? systemSize : nil)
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
    private func stepperButton(action: @escaping () -> Void) -> some View {
        Button {
            action()
            showDotsTemporarily()
        } label: {
            Text(l("menu.fontSizeLetter"))
                .frame(maxWidth: .infinity)
        }
        .tint(.label)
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

// MARK: - Preview

#Preview {
    struct FontSizeStepper_Previews: View {
        @State var size = FontSize.medium

        var body: some View {
            HStack {
                Text("Quran")
                FontSizeStepper(fontSize: $size)
            }
            .padding()
        }
    }

    return FontSizeStepper_Previews()
}
