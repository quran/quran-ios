import QuranKit
import SwiftUI
import UIKit
import XCTest
@testable import NoorUI

@MainActor
final class NoteEditorViewTests: XCTestCase {
    // MARK: Internal

    override func setUp() async throws {
        try await super.setUp()
        originalStyle = ThemeService.shared.themeStyle
        originalMode = ThemeService.shared.appearanceMode
    }

    override func tearDown() async throws {
        ThemeService.shared.themeStyle = originalStyle
        ThemeService.shared.appearanceMode = originalMode
        try await super.tearDown()
    }

    /// The Quiet theme's interface style is always dark, but its pages have light and dark colors.
    func test_quietTheme_usesThePagesColorsForTheAppearanceMode() throws {
        ThemeService.shared.themeStyle = .quiet
        for (mode, style) in [(AppearanceMode.light, UIUserInterfaceStyle.light), (.dark, .dark)] {
            ThemeService.shared.appearanceMode = mode
            let traits = UITraitCollection(userInterfaceStyle: style)

            let textView = try shownTextView(interfaceStyle: .dark)

            let color = try XCTUnwrap(textView.textColor)
            assertEqual(color, ThemeStyle.quiet.textColor.resolvedColor(with: traits), "\(mode)")
        }
    }

    // MARK: Private

    private var originalStyle = ThemeStyle.paper
    private var originalMode = AppearanceMode.auto

    private func shownTextView(interfaceStyle: UIUserInterfaceStyle) throws -> UITextView {
        let ayah = Quran.hafsMadani1405.suras[0].verses[0]
        let note = EditableNote(
            ayahRanges: [ayah ... ayah],
            ayahText: "بِسْمِ اللَّهِ",
            reading: .hafs_1405,
            editedSince: "",
            note: "Reflect deeply"
        )
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 700))
        window.overrideUserInterfaceStyle = interfaceStyle
        window.rootViewController = UIHostingController(rootView: NoteEditorView(note: note, done: {}, delete: nil))
        window.isHidden = false
        defer { window.isHidden = true }
        window.layoutIfNeeded()
        return try XCTUnwrap(textView(in: window))
    }

    private func textView(in view: UIView) -> UITextView? {
        (view as? UITextView) ?? view.subviews.lazy.compactMap { self.textView(in: $0) }.first
    }

    private func assertEqual(_ actual: UIColor, _ expected: UIColor, _ message: String) {
        for (actual, expected) in zip(components(actual), components(expected)) {
            XCTAssertEqual(actual, expected, accuracy: 0.01, message)
        }
    }

    private func components(_ color: UIColor) -> [CGFloat] {
        var (red, green, blue, alpha): (CGFloat, CGFloat, CGFloat, CGFloat) = (0, 0, 0, 0)
        color.getRed(&red, green: &green, blue: &blue, alpha: &alpha)
        return [red, green, blue, alpha]
    }
}
