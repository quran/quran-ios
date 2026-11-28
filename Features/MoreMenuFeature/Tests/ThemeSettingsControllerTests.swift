import SwiftUI
import XCTest
@testable import MoreMenuFeature

@MainActor
final class ThemeSettingsControllerTests: XCTestCase {
    func testSheetContentScrollDoesNotDriveDetentInteraction() throws {
        let sut = ThemeSettingsController(rootView: EmptyView())
        sut.modalPresentationStyle = .formSheet

        sut.loadViewIfNeeded()

        let sheet = try XCTUnwrap(sut.sheetPresentationController)
        XCTAssertFalse(sheet.prefersScrollingExpandsWhenScrolledToEdge)
    }

    func testAccessibilityTextSizesOpenTheSheetFullHeight() {
        typealias Controller = ThemeSettingsController<EmptyView>
        XCTAssertEqual(Controller.initialDetent(for: .large), .medium)
        XCTAssertEqual(Controller.initialDetent(for: .extraExtraExtraLarge), .medium)
        XCTAssertEqual(Controller.initialDetent(for: .accessibilityMedium), .large)
        XCTAssertEqual(Controller.initialDetent(for: .accessibilityExtraExtraExtraLarge), .large)
    }
}
