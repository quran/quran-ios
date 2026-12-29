//
//  AdvancedAudioOptionsView.swift
//  Quran
//
//  Created by Afifi, Mohamed on 12/24/20.
//  Copyright © 2020 Quran.com. All rights reserved.
//

import Localization
import NoorUI
import QueuePlayer
import QuranAudio
import QuranAudioKit
import QuranKit
import QuranLocalization
import SwiftUI
import UIx

@MainActor
struct AdvancedAudioOptionsView: View {
    @StateObject var viewModel: AdvancedAudioOptionsViewModel

    var body: some View {
        CocoaNavigationView {
            AdvancedAudioOptionsRootView(viewModel: viewModel)
        }
        .opaqueBarBeforeLiquidGlass()
    }
}

private extension CocoaNavigationView {
    /// From iOS 26, keeps the system's Liquid Glass bar, which an opaque background would hide.
    func opaqueBarBeforeLiquidGlass() -> Self {
        if #available(iOS 26.0, *) {
            return self
        }
        return standardAppearance(.opaqueBackground().backgroundColor(.systemBackground))
            .scrollEdgeAppearance(.opaqueBackground().backgroundColor(.systemBackground))
    }
}

@MainActor
private struct AdvancedAudioOptionsRootView: View {
    @StateObject var viewModel: AdvancedAudioOptionsViewModel

    var body: some View {
        AdvancedAudioOptionsRootViewUI(
            reciterName: viewModel.reciter.localizedName,
            fromVerse: viewModel.fromVerse,
            toVerse: viewModel.toVerse,
            endAt: viewModel.endAt,
            playUpToSelection: viewModel.playUpToSelection,
            verseRuns: $viewModel.verseRuns,
            listRuns: $viewModel.listRuns,
            verseDelay: $viewModel.verseDelay,
            repetitionDelay: $viewModel.repetitionDelay,
            playbackRate: viewModel.playbackRate,
            dimsOtherAyahs: $viewModel.dimsOtherAyahs,
            dismiss: { viewModel.close() },
            play: { viewModel.play() },
            updateFromVerseTo: { viewModel.updateFromVerseTo($0) },
            updateToVerseTo: { viewModel.updateToVerseTo($0) },
            selectPlayUpTo: { viewModel.selectPlayUpTo($0) },
            updatePlaybackRate: { viewModel.updatePlaybackRate(to: $0) },
            recitersViewController: { viewModel.recitersViewController() },
            openHelp: openHelp
        )
    }

    /// Nil where help can't open, which leaves the link out.
    private var openHelp: Action? {
        guard viewModel.canOpenHelp else {
            return nil
        }
        return { [viewModel] in viewModel.openAudioOptionsHelp() }
    }
}

@MainActor
struct AdvancedAudioOptionsRootViewUI: View {
    // MARK: Internal

    let reciterName: String
    let fromVerse: AyahNumber
    let toVerse: AyahNumber
    let endAt: EndAtChoice
    let playUpToSelection: EndAtChoice?
    @Binding var verseRuns: Runs
    @Binding var listRuns: Runs
    @Binding var verseDelay: VerseDelay
    @Binding var repetitionDelay: RepetitionDelay
    let playbackRate: Float
    @Binding var dimsOtherAyahs: Bool
    let dismiss: @MainActor @Sendable () -> Void
    let play: @MainActor @Sendable () -> Void
    let updateFromVerseTo: ItemAction<AyahNumber>
    let updateToVerseTo: ItemAction<AyahNumber>
    let selectPlayUpTo: (EndAtChoice) -> Void
    let updatePlaybackRate: (Float) -> Void
    let recitersViewController: () -> UIViewController
    /// Opens the help page about the sheet's options.
    let openHelp: Action?

    @Environment(\.navigator) var navigator: Navigator?

    var body: some View {
        NoorList {
            NoorBasicSection {
                NoorListItem(
                    image: .init(.reciter),
                    title: .text(l("audio.reciter")),
                    subtitle: .init(text: .text(reciterName), location: .trailing),
                    accessory: .disclosureIndicator,
                    action: .sync {
                        navigator?.push {
                            // The reciter list reads the safe area itself, so its background reaches the
                            // sheet's sides and bottom, past the home indicator and iPhone Duo's vertical bar, and
                            // its top under a Liquid Glass bar.
                            StaticViewControllerRepresentable(viewController: recitersViewController())
                                .ignoresSafeArea(.container, edges: reciterListEdges)
                        }
                    }
                )

                NoorMenuRow(
                    title: l("audio.playback-speed"),
                    image: .playbackSpeed,
                    items: PlaybackSpeed.supportedRates,
                    selection: playbackRateBinding,
                    label: PlaybackSpeed.formatted
                )
            }

            NoorBasicSection(
                title: l("audio.playback-ayah-range"),
                footer: l("audio.end-at.description"),
                // The sheet's one link to help, where it already explains itself.
                footerLink: openHelp.map { NoorTextLink(l("link.learn-more"), action: $0) }
            ) {
                AyahRangePicker(
                    fromVerse: fromVerse,
                    toVerse: toVerse,
                    updateFromVerseTo: updateFromVerseTo,
                    updateToVerseTo: updateToVerseTo
                )

                NoorMenuRow(
                    title: l("audio.play-up-to"),
                    image: .playUpTo,
                    items: EndAtChoice.menuChoices,
                    selectedItem: playUpToSelection,
                    value: endAt.localizedName,
                    onSelect: selectPlayUpTo
                ) { choice in
                    Text(choice.localizedName)
                }
            }

            AudioRepeatSection(
                .eachVerse,
                runs: $verseRuns,
                delays: VerseDelay.sorted,
                delay: $verseDelay,
                delayLabel: \.localizedDescription
            )

            AudioRepeatSection(
                .setOfVerses,
                runs: $listRuns,
                delays: RepetitionDelay.sorted,
                delay: $repetitionDelay,
                delayLabel: \.localizedDescription
            )

            NoorBasicSection(footer: l("audio.dim-other-ayahs.footer")) {
                NoorToggleRow(
                    title: l("audio.dim-other-ayahs.title"),
                    image: .dimOtherAyahs,
                    isOn: $dimsOtherAyahs
                )
            }
        }
        .noorListIconColumn()
        .navigationTitle(l("audio.options"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            CloseToolbarItem(action: dismiss)

            PrimaryActionToolbarItem(
                image: .play,
                accessibilityLabel: l("audio.play"),
                action: play
            )
        }
    }

    // MARK: Private

    /// The sheet edges the reciter list's background reaches. Before iOS 26, the list stops at the opaque bar.
    private var reciterListEdges: Edge.Set {
        if #available(iOS 26.0, *) {
            .all
        } else {
            [.horizontal, .bottom]
        }
    }

    private var playbackRateBinding: Binding<Float> {
        Binding(
            get: { playbackRate },
            set: { updatePlaybackRate($0) }
        )
    }
}
