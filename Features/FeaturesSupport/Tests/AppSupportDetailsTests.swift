//
//  AppSupportDetailsTests.swift
//

import SystemDependenciesFake
import XCTest
@testable import FeaturesSupport

final class AppSupportDetailsTests: XCTestCase {
    func test_text_joinsVersionDeviceAndSystemWithBars() {
        let details = AppSupportDetails(appVersion: "3.1.4 (1)", device: "iPhone18,3", systemVersion: "27.2")

        XCTAssertEqual(details.text, "3.1.4 (1)|iPhone18,3|27.2")
    }

    @MainActor
    func test_current_readsTheVersionAndBuildFromTheBundle() {
        let bundle = SystemBundleFake()
        bundle.info["CFBundleShortVersionString"] = "3.1.4"
        bundle.info["CFBundleVersion"] = "7"

        let details = AppSupportDetails.current(bundle: bundle)

        XCTAssertEqual(details.appVersion, "3.1.4 (7)")
        XCTAssertFalse(details.device.isEmpty)
        XCTAssertFalse(details.systemVersion.isEmpty)
    }

    @MainActor
    func test_current_saysUnknownWhenTheBundleHasNoVersion() {
        XCTAssertEqual(AppSupportDetails.current(bundle: SystemBundleFake()).appVersion, "Unknown")
    }
}
