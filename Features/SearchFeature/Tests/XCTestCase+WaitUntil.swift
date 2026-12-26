//
//  XCTestCase+WaitUntil.swift
//
//
//  Created by Mohamed Afifi on 2026-12-25.
//

import XCTest

@MainActor
extension XCTestCase {
    func waitUntil(
        timeout: TimeInterval = 10,
        condition: @escaping @MainActor () -> Bool,
        file: StaticString = #filePath,
        line: UInt = #line
    ) async {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if condition() {
                return
            }
            try? await Task.sleep(nanoseconds: 10_000_000)
        }
        XCTFail("Condition was not met in time", file: file, line: line)
    }
}
