//
//  NetworkConnectivity.swift
//

import Combine
import Foundation
import Network

public enum NetworkConnectivity {
    /// Whether the device has a network connection: `true` until the system reports otherwise, then every change.
    /// It observes the network for as long as there is a subscription.
    public static var isConnected: AnyPublisher<Bool, Never> {
        Deferred {
            let subject = CurrentValueSubject<Bool, Never>(true)
            let monitor = NWPathMonitor()
            monitor.pathUpdateHandler = { subject.send($0.status != .unsatisfied) }
            monitor.start(queue: DispatchQueue(label: "com.quran.network-connectivity"))
            return subject
                .removeDuplicates()
                .handleEvents(receiveCancel: { monitor.cancel() })
        }
        .eraseToAnyPublisher()
    }
}
