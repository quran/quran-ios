//
//  ResourceStatus+Connection.swift
//

import Combine

extension Publisher where Output == ReadingResourcesService.ResourceStatus, Failure == Never {
    /// Reports downloads as waiting for connection while `isConnected` is `false`.
    /// The system keeps such downloads and resumes them by itself once the connection is back.
    func waitingForConnection(_ isConnected: some Publisher<Bool, Never>) -> some Publisher<Output, Never> {
        scan((id: 0, status: Output.ready)) { previous, status in (previous.id + 1, status) }
            .combineLatest(isConnected.removeDuplicates())
            // A connection change matters only to a download. Don't repeat other statuses, as `ready` reloads the pages.
            .removeDuplicates { previous, current in
                guard previous.0.id == current.0.id else { return false }
                if case .downloading = current.0.status { return false }
                return true
            }
            .map { update, isConnected in
                if case .downloading(let progress) = update.status, !isConnected {
                    return .waitingForConnection(progress: progress)
                }
                return update.status
            }
    }
}
