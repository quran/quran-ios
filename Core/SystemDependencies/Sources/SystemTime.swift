//
//  SystemTime.swift
//
//
//  Created by Mohamed Afifi on 2023-05-07.
//

import Foundation

public protocol SystemTime {
    var now: Date { get }
    /// Seconds since the device started, for measuring short times. Unlike `now`, setting the clock doesn't change it.
    var uptime: TimeInterval { get }
}

public struct DefaultSystemTime: SystemTime {
    // MARK: Lifecycle

    public init() { }

    // MARK: Public

    public var now: Date {
        Date()
    }

    public var uptime: TimeInterval {
        ProcessInfo.processInfo.systemUptime
    }
}
