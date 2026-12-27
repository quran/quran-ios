//
//  SimulatorAccessibility.swift
//

import Foundation

/// SwiftUI builds its accessibility tree only while the simulator has accessibility on. UI automation tools
/// turn it on and leave it on, so without this the tests pass on a used simulator and fail on CI's new one.
enum SimulatorAccessibility {
    // MARK: Internal

    static func enable() {
        guard let library = dlopen("/usr/lib/libAccessibility.dylib", RTLD_NOW),
              let symbol = dlsym(library, "_AXSApplicationAccessibilitySetEnabled")
        else {
            preconditionFailure("Can't turn on the simulator's accessibility, which the accessibility tests need.")
        }
        unsafeBitCast(symbol, to: SetEnabled.self)(1)
    }

    // MARK: Private

    private typealias SetEnabled = @convention(c) (Int32) -> Void
}
