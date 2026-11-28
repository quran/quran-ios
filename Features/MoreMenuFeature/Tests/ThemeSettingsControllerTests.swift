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

    func testPresentedAtAccessibilityTextSize_opensAtTheLargeDetent() throws {
        guard #available(iOS 17.0, *) else { throw XCTSkip("Trait overrides need iOS 17") }
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 402, height: 874))
        let presenter = UIViewController()
        presenter.traitOverrides.preferredContentSizeCategory = .accessibilityExtraExtraExtraLarge
        window.rootViewController = presenter
        window.makeKeyAndVisible()
        defer { window.isHidden = true }

        let sut = ThemeSettingsController(rootView: EmptyView())
        sut.modalPresentationStyle = .formSheet
        presenter.present(sut, animated: false)

        let sheet = try XCTUnwrap(sut.sheetPresentationController)
        XCTAssertEqual(sheet.selectedDetentIdentifier, .large)
        sut.dismiss(animated: false)
    }
}
