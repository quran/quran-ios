//
//  AccountSyncView.swift
//
//
//  Created by Mohamed Afifi on 2026-10-28.
//

import Localization
import NoorUI
import SwiftUI
import UIx

struct AccountSyncView: View {
    @StateObject var viewModel: AccountSyncViewModel

    var body: some View {
        AccountSyncViewUI(
            profile: AccountProfile(viewModel.user),
            activity: viewModel.activity,
            heldRows: viewModel.heldRows,
            recentRuns: viewModel.recentRuns,
            error: $viewModel.error,
            scrollsToHeldItems: $viewModel.scrollsToHeldItems,
            start: { await viewModel.start() },
            syncNow: { viewModel.syncNow() },
            edit: { await viewModel.editor.edit($0) },
            openNotSyncingHelp: { viewModel.openNotSyncingHelp() },
            showActivity: { viewModel.showActivity() },
            openProfile: { viewModel.openQuranComProfile() },
            signOut: { await viewModel.requestSignOut() }
        )
        .signOutConfirmation(
            isPresented: $viewModel.isSignOutConfirmationPresented,
            warning: viewModel.signOutWarning,
            review: { viewModel.reviewUnsyncedItems() },
            signOut: { await viewModel.signOutOfQuranCom() }
        )
        .heldItemEditing(viewModel.editor)
    }
}

private struct AccountSyncViewUI: View {
    // MARK: Internal

    let profile: AccountProfile
    let activity: SyncActivity
    let heldRows: [HeldItemRow]
    let recentRuns: [SyncRunRow]
    @Binding var error: Error?
    @Binding var scrollsToHeldItems: Bool
    let start: AsyncAction
    let syncNow: Action
    let edit: @MainActor (HeldItemRow.Edit) async -> Void
    let openNotSyncingHelp: Action
    let showActivity: Action
    let openProfile: Action
    let signOut: AsyncAction

    var body: some View {
        ScrollViewReader { proxy in
            list
                .onChange(of: scrollsToHeldItems) { scrolls in
                    guard scrolls else { return }
                    scrollsToHeldItems = false
                    withAnimation(NoorAnimation.standard) {
                        proxy.scrollTo(Self.heldItemsID, anchor: .top)
                    }
                }
        }
        .task { await start() }
        .errorAlert(error: $error)
        .noorListIconColumn()
    }

    // MARK: Private

    private static let heldItemsID = "held-items"

    @ScaledMetric private var avatarLength = 88.0
    @ScaledMetric private var headerSpacing = 6.0

    private var list: some View {
        NoorList {
            Section {
                header
                    .listRowBackground(Color.clear)
            }

            Section {
                // Refreshes "Synced 2 minutes ago".
                TimelineView(.periodic(from: .now, by: 60)) { _ in
                    SyncStatusView(summary: SyncStatusSummary(activity), syncNow: syncNow)
                }
            }

            if !heldRows.isEmpty {
                NoorBasicSection(
                    title: lFormat("sync.held.header", NumberFormatter.shared.format(heldRows.count)),
                    footer: l("sync.held.footer"),
                    // The help page has one fix per reason these rows give.
                    footerLink: NoorTextLink(l("sync.held.footer.help"), action: openNotSyncingHelp)
                ) {
                    ForEach(heldRows.prefix(AccountSyncViewModel.previewCount)) { row in
                        HeldItemRowView(row: row) {
                            if let rowEdit = row.edit {
                                HeldItemEditButton(edit: rowEdit, title: row.title, action: edit)
                            }
                        }
                    }
                    if heldRows.count > AccountSyncViewModel.previewCount {
                        SyncLinkRow(
                            title: lFormat("sync.held.show-all", NumberFormatter.shared.format(heldRows.count)),
                            action: showActivity,
                            background: Color.cautionBackground
                        )
                    }
                }
                .id(Self.heldItemsID)
            }

            NoorBasicSection(title: l("sync.runs.header")) {
                if recentRuns.isEmpty {
                    NoSyncRunsView()
                } else {
                    ForEach(recentRuns) { run in
                        SyncRunRowView(row: run)
                    }
                    SyncLinkRow(title: l("sync.runs.see-all"), action: showActivity)
                }
            }

            NoorBasicSection {
                NoorListItem(
                    image: .init(.profile),
                    title: .text(l("setting.quran_account.profile")),
                    accessory: .image(.externalLink, color: Color.tertiaryLabel),
                    action: .sync { openProfile() }
                )

                NoorListItem(
                    image: .init(.signOut, color: .red),
                    title: .text(l("setting.quran_account.sign_out")),
                    titleColor: .red,
                    action: .async { await signOut() }
                )
            }
        }
    }

    private var header: some View {
        VStack(spacing: headerSpacing) {
            AccountAvatar(profile: profile, length: avatarLength)
                .padding(.bottom, headerSpacing)

            if let name = profile.name {
                Text(name)
                    .font(.title2.weight(.bold))
                    .foregroundStyle(Color.label)
            }

            if let email = profile.email {
                Text(email)
                    .font(.subheadline)
                    .foregroundStyle(Color.secondaryLabel)
            }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    AccountSyncViewUI(
        profile: AccountProfile(.init(id: "1", name: "Aisha Rahman", email: "aisha.rahman@example.com")),
        activity: SyncActivity(
            status: .succeeded(at: Date().addingTimeInterval(-120)),
            runs: [
                .init(
                    startedAt: Date().addingTimeInterval(-125),
                    endedAt: Date().addingTimeInterval(-120),
                    trigger: .manual,
                    result: .succeeded,
                    attempts: 1,
                    pushed: 3,
                    pulled: 1,
                    held: 0,
                    error: nil
                ),
            ],
            heldItems: []
        ),
        heldRows: [],
        recentRuns: [
            SyncRunRow(.init(
                startedAt: Date().addingTimeInterval(-125),
                endedAt: Date().addingTimeInterval(-120),
                trigger: .manual,
                result: .succeeded,
                attempts: 1,
                pushed: 3,
                pulled: 1,
                held: 0,
                error: nil
            )),
        ],
        error: .constant(nil),
        scrollsToHeldItems: .constant(false),
        start: {},
        syncNow: {},
        edit: { _ in },
        openNotSyncingHelp: {},
        showActivity: {},
        openProfile: {},
        signOut: {}
    )
}
