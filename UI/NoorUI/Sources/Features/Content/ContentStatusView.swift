//
//  ContentStatusView.swift
//
//
//  Created by Mohamed Afifi on 2023-02-20.
//

import Localization
import SwiftUI

public struct ContentStatusView: View {
    public enum State {
        case downloading(progress: Double)
        case waitingForConnection(progress: Double)
        case error(_ error: Error, retry: () -> Void)
    }

    // MARK: Lifecycle

    public init(state: State) {
        self.state = state
    }

    // MARK: Public

    public var body: some View {
        VStack {
            Spacer()
            switch state {
            case .downloading(let progress):
                downloadingView(progress, title: l("downloading_title"))
            case .waitingForConnection(let progress):
                downloadingView(progress, title: l("downloading.waiting-for-connection"))
            case let .error(error, retry):
                errorView(error, retry: retry)
            }
            Spacer()
            Spacer()
        }
        .padding()
    }

    // MARK: Private

    private let state: State

    private func downloadingView(_ progress: Double, title: String) -> some View {
        VStack {
            ProgressView(value: progress, total: 1)
            Text(title)
        }
    }

    private func errorView(_ error: Error, retry: @escaping () -> Void) -> some View {
        VStack {
            Text(l("error.message.general"))
            Text(error.localizedDescription)
                .font(.callout)
                .padding(.bottom)
            Button(action: retry) {
                Text(l("button.retry"))
            }
        }
        // An error that wraps onto a second line stays centered under the first.
        .multilineTextAlignment(.center)
    }
}

struct PreparingContent_Previews: PreviewProvider {
    static var previews: some View {
        Group {
            ContentStatusView(state: .downloading(progress: 0.4))
            ContentStatusView(state: .waitingForConnection(progress: 0.4))
            ContentStatusView(state: .error(URLError(.notConnectedToInternet) as NSError, retry: {}))
        }
        .preferredColorScheme(.light)
    }
}
