//
//  AudioBannerViewUI.swift
//
//
//  Created by Mohamed Afifi on 2024-09-02.
//

import Localization
import SwiftUI
import UIKit
import UIx

public enum AudioBannerState {
    case playing(paused: Bool, rate: Float)
    case readyToPlay(reciter: String)
    case downloading(progress: Double)
}

public struct AudioBannerActions {
    let play: () -> Void
    let pause: () -> Void
    let resume: () -> Void
    let stop: () -> Void
    let backward: () -> Void
    let forward: () -> Void
    let cancelDownloading: AsyncAction
    let reciters: () -> Void
    let more: () -> Void
    let setPlaybackRate: (Float) -> Void

    public init(
        play: @escaping () -> Void,
        pause: @escaping () -> Void,
        resume: @escaping () -> Void,
        stop: @escaping () -> Void,
        backward: @escaping () -> Void,
        forward: @escaping () -> Void,
        cancelDownloading: @escaping AsyncAction,
        reciters: @escaping () -> Void,
        more: @escaping () -> Void,
        setPlaybackRate: @escaping (Float) -> Void
    ) {
        self.play = play
        self.pause = pause
        self.resume = resume
        self.stop = stop
        self.backward = backward
        self.forward = forward
        self.cancelDownloading = cancelDownloading
        self.reciters = reciters
        self.more = more
        self.setPlaybackRate = setPlaybackRate
    }
}

public struct AudioBannerViewUI: View {
    private let state: AudioBannerState
    private let actions: AudioBannerActions
    private let options: AudioOptionsSummary

    public init(state: AudioBannerState, actions: AudioBannerActions, options: AudioOptionsSummary) {
        self.state = state
        self.actions = actions
        self.options = options
    }

    public var body: some View {
        // Capped outside the content, so its scaled width and corner radius follow the capped size too.
        AudioBannerContent(state: state, actions: actions, options: options)
            .dynamicTypeSize(...AudioControlMetrics.maximumBannerTextSize)
    }
}

private struct AudioBannerContent: View {
    let state: AudioBannerState
    let actions: AudioBannerActions
    let options: AudioOptionsSummary
    @ScaledMetric private var maxWidth = 500

    var body: some View {
        ZStack {
            switch state {
            case .playing(let paused, let rate):
                AudioPlaying(paused: paused, currentRate: rate, actions: actions, options: options)
            case .readyToPlay(let reciter):
                ReadyToPlay(reciter: reciter, actions: actions, options: options)
            case .downloading(let progress):
                Downloading(progress: progress, actions: actions)
            }
        }
        .font(.title2)
        .frame(maxWidth: maxWidth)
        .audioBannerBackground()
    }
}

private struct AudioPlaying: View {
    private enum Control {
        case stop
        case rate
        case backward
        case playPause
        case forward
        case more
    }

    private struct Layout {
        let showsRate: Bool
        let positions: [Control: CGPoint]

        func position(for control: Control) -> CGPoint {
            positions[control, default: .zero]
        }
    }

    let paused: Bool
    let currentRate: Float
    let actions: AudioBannerActions
    let options: AudioOptionsSummary

    @Environment(\.layoutDirection) private var layoutDirection
    @ScaledMetric private var minimumRateSpacing = 4.0
    @State private var controlSizes: [Control: CGSize] = [:]

    private var rateMenu: some View {
        Menu {
            ForEach(PlaybackSpeed.supportedRates, id: \.self) { value in
                Button(PlaybackSpeed.formatted(value)) { actions.setPlaybackRate(value) }
            }
        } label: {
            AudioControlLabel {
                Text(PlaybackSpeed.formatted(currentRate))
                    .font(.footnote)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 6)
                    .background(Color(.systemGray5))
                    .clipShape(Capsule())
            }
        }
    }

    var body: some View {
        GeometryReader { geometry in
            let layout = makeLayout(availableWidth: geometry.size.width)

            ZStack {
                Button(action: actions.stop) {
                    AudioControlLabel {
                        NoorSystemImage.stop.image
                            .padding()
                    }
                }
                .onSizeChange { updateSize($0, for: .stop) }
                .position(layout.position(for: .stop))

                if layout.showsRate {
                    rateMenu
                        .position(layout.position(for: .rate))
                }

                AudioControlButton(image: .backward, action: actions.backward)
                    .onSizeChange { updateSize($0, for: .backward) }
                    .position(layout.position(for: .backward))

                AudioControlButton(image: paused ? .play : .pause, action: paused ? actions.resume : actions.pause)
                    .onSizeChange { updateSize($0, for: .playPause) }
                    .position(layout.position(for: .playPause))

                AudioControlButton(image: .forward, action: actions.forward)
                    .onSizeChange { updateSize($0, for: .forward) }
                    .position(layout.position(for: .forward))

                AudioOptionsButton(summary: options, action: actions.more)
                    .onSizeChange { updateSize($0, for: .more) }
                    .position(layout.position(for: .more))

                rateMenu
                    .fixedSize()
                    .onSizeChange { updateSize($0, for: .rate) }
                    .hidden()
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .frame(height: measuredHeight)
    }

    private var measuredHeight: CGFloat {
        max(AudioControlMetrics.minimumTapLength, controlSizes.values.map(\.height).max() ?? 0)
    }

    private func makeLayout(availableWidth: CGFloat) -> Layout {
        let stopSize = size(for: .stop)
        let rateSize = size(for: .rate)
        let backwardSize = size(for: .backward)
        let playPauseSize = size(for: .playPause)
        let moreSize = size(for: .more)

        let centerY = measuredHeight / 2
        let playPauseX = availableWidth / 2 - playPauseSize.width / 2
        let backwardX = playPauseX - backwardSize.width

        var logicalXPositions: [Control: CGFloat] = [
            .stop: 0,
            .more: availableWidth - moreSize.width,
            .playPause: playPauseX,
            .backward: backwardX,
            .forward: playPauseX + playPauseSize.width,
        ]

        let rateXAvailableSpace = backwardX - stopSize.width - 2 * minimumRateSpacing
        let rateX = stopSize.width + minimumRateSpacing + rateXAvailableSpace / 2 - rateSize.width / 2
        let showsRate = controlSizes[.rate] != nil && rateXAvailableSpace >= rateSize.width
        if showsRate {
            logicalXPositions[.rate] = rateX
        }

        let positions = Dictionary(
            uniqueKeysWithValues: logicalXPositions.map { control, logicalX in
                let centerX = logicalX + size(for: control).width / 2
                let x = layoutDirection == .leftToRight ? centerX : availableWidth - centerX
                return (control, CGPoint(x: x, y: centerY))
            }
        )
        return Layout(showsRate: showsRate, positions: positions)
    }

    private func size(for control: Control) -> CGSize {
        controlSizes[control] ?? CGSize(width: AudioControlMetrics.minimumTapLength, height: AudioControlMetrics.minimumTapLength)
    }

    private func updateSize(_ size: CGSize, for control: Control) {
        guard controlSizes[control] != size else { return }
        controlSizes[control] = size
    }
}

private struct ReadyToPlay: View {
    let reciter: String
    let actions: AudioBannerActions
    let options: AudioOptionsSummary

    var body: some View {
        ZStack {
            HStack {
                Button(action: actions.play) {
                    AudioControlLabel {
                        NoorSystemImage.play.image
                            .padding()
                    }
                }
                Spacer()
                Text(reciter)
                    .font(.body)
                    .lineLimit(1)
                Spacer()
                AudioOptionsButton(summary: options, action: actions.more)
            }
            .background {
                Button(action: actions.reciters) {
                    Color.clear
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .contentShape(Rectangle())
                }
                .buttonStyle(CustomButtonStyle { config in
                    config.label
                        .readyToPlayBackground(isPressed: config.isPressed)
                })
            }
        }
    }
}

private struct Downloading: View {
    let progress: Double
    let actions: AudioBannerActions
    var body: some View {
        HStack {
            AsyncButton(action: actions.cancelDownloading) {
                AudioControlLabel {
                    NoorSystemImage.cancel.image
                        .padding()
                }
                .overlay(Divider(), alignment: .trailing)
            }

            Spacer()
            VStack {
                ProgressView(value: progress)
                    .progressViewStyle(LinearProgressViewStyle())

                Text(l("downloading_title"))
                    .font(.body)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.trailing)
        }
    }
}

private struct BannerBackground: View {
    let color: Color
    @ScaledMetric private var cornerRadius = Dimensions.cornerRadius

    var body: some View {
        color
            .background(.thinMaterial)
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
            .ignoresSafeArea(edges: [.bottom, .leading, .trailing])
            .shadow(color: .label.opacity(0.33), radius: 2)
    }
}

private extension View {
    @ViewBuilder
    func readyToPlayBackground(isPressed: Bool) -> some View {
        if #available(iOS 26.0, *) {
            background {
                Color.systemFill
                    .opacity(isPressed ? 1 : 0)
                    .clipShape(Capsule())
            }
        } else {
            background(BannerBackground(color: isPressed ? .systemFill : Color.clear))
        }
    }

    @ViewBuilder
    func audioBannerBackground() -> some View {
        if #available(iOS 26.1, *) {
            glassEffect(in: .capsule)
                .padding(.horizontal)
        } else {
            background(BannerBackground(color: .clear))
        }
    }
}

#Preview("Compact Playing") {
    let actions = AudioBannerActions(
        play: {},
        pause: {},
        resume: {},
        stop: {},
        backward: {},
        forward: {},
        cancelDownloading: {},
        reciters: {},
        more: {},
        setPlaybackRate: { _ in }
    )
    AudioBannerViewUI(
        state: .playing(paused: false, rate: 1),
        actions: actions,
        options: .init()
    )
    .frame(width: 300)
    .background(Color.systemGroupedBackground)
}

#Preview {
    struct PreviewView: View {
        let actions = AudioBannerActions(
            play: {},
            pause: {},
            resume: {},
            stop: {},
            backward: {},
            forward: {},
            cancelDownloading: {},
            reciters: {},
            more: {},
            setPlaybackRate: { _ in }
        )

        let readyToPlay = AudioBannerState.readyToPlay(reciter: "Mishary Al-afasy")
        let playing = AudioBannerState.playing(paused: false, rate: 1.0)
        let downloading = AudioBannerState.downloading(progress: 0.7)
        var state: AudioBannerState {
            switch counter % 3 {
            case 0: readyToPlay
            case 1: playing
            default: downloading
            }
        }

        @State var counter: Int = 1

        var body: some View {
            VStack {
                Spacer()
                Button {
                    counter += 1
                } label: {
                    Text("Rotate")
                }
                Spacer()
                Group {
                    AudioBannerViewUI(state: state, actions: actions, options: .init())
                }
            }
            .frame(maxWidth: .infinity)
            .background(Color.systemGroupedBackground)
        }
    }

    return PreviewView()
}

#Preview("Audio option indicators") {
    let actions = AudioBannerActions(
        play: {}, pause: {}, resume: {}, stop: {}, backward: {}, forward: {},
        cancelDownloading: {}, reciters: {}, more: {}, setPlaybackRate: { _ in }
    )
    ScrollView {
        VStack {
            AudioBannerViewUI(state: .downloading(progress: 0.3), actions: actions, options: .init())
            AudioBannerViewUI(state: .downloading(progress: 0.3), actions: actions, options: .init(rate: 0.5))
            AudioBannerViewUI(state: .readyToPlay(reciter: "Mishary Al-afasy"), actions: actions, options: .init())
            AudioBannerViewUI(
                state: .readyToPlay(reciter: "Mishary Al-afasy"), actions: actions,
                options: .init(rate: 0.5, verseRuns: .finite(3), rangeRuns: .finite(2))
            )
            AudioBannerViewUI(
                state: .playing(paused: false, rate: 0.5), actions: actions,
                options: .init(rate: 0.5, verseRuns: .finite(3), rangeRuns: .finite(2))
            )
            AudioBannerViewUI(
                state: .playing(paused: true, rate: 1), actions: actions,
                options: .init(rangeRuns: .indefinite)
            )
            AudioBannerViewUI(
                state: .playing(paused: true, rate: 1), actions: actions,
                options: .init()
            )
            AudioBannerViewUI(
                state: .readyToPlay(reciter: "مشاري العفاسي"), actions: actions,
                options: .init()
            )
            .environment(\.layoutDirection, .rightToLeft)
            .dynamicTypeSize(.xxLarge)
            AudioBannerViewUI(
                state: .readyToPlay(reciter: "مشاري العفاسي"), actions: actions,
                options: .init(rate: 0.5, verseRuns: .finite(3), rangeRuns: .finite(2))
            )
            .environment(\.layoutDirection, .rightToLeft)
            .dynamicTypeSize(.xxLarge)
            AudioBannerViewUI(
                state: .readyToPlay(reciter: "مشاري العفاسي"), actions: actions,
                options: .init(rate: 0.5, verseRuns: .finite(3), rangeRuns: .finite(2))
            )
            .environment(\.layoutDirection, .rightToLeft)
            .dynamicTypeSize(.accessibility1)
        }
        .padding(.vertical)
    }
    .background(Color.systemGroupedBackground)
}
