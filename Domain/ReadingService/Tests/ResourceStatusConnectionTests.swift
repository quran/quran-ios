//
//  ResourceStatusConnectionTests.swift
//

import Combine
import XCTest
@testable import ReadingService

final class ResourceStatusConnectionTests: XCTestCase {
    // MARK: Internal

    override func setUp() {
        statuses = PassthroughSubject()
        isConnected = CurrentValueSubject(true)
        received = []
        cancellable = statuses
            .waitingForConnection(isConnected)
            .sink { [unowned self] in received.append($0) }
    }

    override func tearDown() {
        cancellable = nil
    }

    func test_downloadWaitsWhileDisconnectedThenResumes() {
        statuses.send(.downloading(progress: 0.3))
        isConnected.send(false)
        isConnected.send(true)
        statuses.send(.downloading(progress: 0.4))

        XCTAssertEqual(received, [
            .downloading(progress: 0.3),
            .waitingForConnection(progress: 0.3),
            .downloading(progress: 0.3),
            .downloading(progress: 0.4),
        ])
    }

    func test_downloadStartedWhileDisconnectedWaits() {
        isConnected.send(false)
        statuses.send(.downloading(progress: 0))

        XCTAssertEqual(received, [.waitingForConnection(progress: 0)])
    }

    func test_connectionChangesDoNotRepeatOtherStatuses() {
        let error = NSError(domain: "test", code: 1)
        statuses.send(.ready)
        isConnected.send(false)
        isConnected.send(true)
        statuses.send(.error(error))
        isConnected.send(false)

        XCTAssertEqual(received, [.ready, .error(error)])
    }

    func test_repeatedReadyIsReportedForEachReading() {
        statuses.send(.ready)
        statuses.send(.ready)

        XCTAssertEqual(received, [.ready, .ready])
    }

    // MARK: Private

    private var statuses: PassthroughSubject<ReadingResourcesService.ResourceStatus, Never>!
    private var isConnected: CurrentValueSubject<Bool, Never>!
    private var received: [ReadingResourcesService.ResourceStatus] = []
    private var cancellable: AnyCancellable?
}
