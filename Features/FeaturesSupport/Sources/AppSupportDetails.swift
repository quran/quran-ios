//
//  AppSupportDetails.swift
//

import Foundation
import SystemDependencies
import UIKit

/// What the support team needs to know about the app a message comes from: its version, the device and iOS.
///
/// The Contact Us form and the help pages both send it as one line, such as `3.1.4 (1)|iPhone18,3|27.2`,
/// so a message that starts on a help page names the same build as one sent from Settings.
public struct AppSupportDetails: Equatable, Sendable {
    // MARK: Lifecycle

    public init(appVersion: String, device: String, systemVersion: String) {
        self.appVersion = appVersion
        self.device = device
        self.systemVersion = systemVersion
    }

    // MARK: Public

    /// The version and build, such as `3.1.4 (1)`.
    public let appVersion: String
    /// The hardware model, such as `iPhone18,3`.
    public let device: String
    /// The iOS version, such as `27.2`.
    public let systemVersion: String

    /// The details as the one line the Contact Us form stores.
    public var text: String {
        [appVersion, device, systemVersion].joined(separator: "|")
    }

    /// The details of the running app on this device.
    @MainActor
    public static func current(bundle: SystemBundle) -> AppSupportDetails {
        AppSupportDetails(
            appVersion: bundle.versionAndBuild ?? "Unknown",
            device: hardwareModel,
            systemVersion: UIDevice.current.systemVersion
        )
    }

    // MARK: Private

    private static var hardwareModel: String {
        var utsnameInstance = utsname()
        uname(&utsnameInstance)
        let optionalString: String? = withUnsafePointer(to: &utsnameInstance.machine) {
            $0.withMemoryRebound(to: CChar.self, capacity: 1) { String(validatingUTF8: $0) }
        }
        return optionalString ?? "Unknown"
    }
}
