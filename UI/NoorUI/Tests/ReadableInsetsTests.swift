import SwiftUI
import XCTest
@testable import NoorUI

final class ReadableInsetsTests: XCTestCase {
    // A window whose physical left inset is 12 and right inset is 40, with leading and trailing
    // in each layout direction.
    private let leftToRightInsets = EdgeInsets(top: 24, leading: 12, bottom: 20, trailing: 40)
    private let rightToLeftInsets = EdgeInsets(top: 24, leading: 40, bottom: 20, trailing: 12)

    func test_innerLeft_leftToRight_dropsTheLeftInset() {
        let insets = pageSafeAreaInsets(leftToRightInsets, pageInnerSide: .left, layoutDirection: .leftToRight)

        XCTAssertEqual(insets, EdgeInsets(top: 24, leading: 0, bottom: 20, trailing: 40))
    }

    func test_innerLeft_rightToLeft_dropsTheLeftInset() {
        let insets = pageSafeAreaInsets(rightToLeftInsets, pageInnerSide: .left, layoutDirection: .rightToLeft)

        XCTAssertEqual(insets, EdgeInsets(top: 24, leading: 40, bottom: 20, trailing: 0))
    }

    func test_innerRight_leftToRight_dropsTheRightInset() {
        let insets = pageSafeAreaInsets(leftToRightInsets, pageInnerSide: .right, layoutDirection: .leftToRight)

        XCTAssertEqual(insets, EdgeInsets(top: 24, leading: 12, bottom: 20, trailing: 0))
    }

    func test_innerRight_rightToLeft_dropsTheRightInset() {
        let insets = pageSafeAreaInsets(rightToLeftInsets, pageInnerSide: .right, layoutDirection: .rightToLeft)

        XCTAssertEqual(insets, EdgeInsets(top: 24, leading: 0, bottom: 20, trailing: 12))
    }

    func test_symmetricSideInsets_dropsTheInnerSideInset() {
        // Like a big iPhone in landscape, with the Dynamic Island's inset mirrored on the other edge.
        let windowInsets = EdgeInsets(top: 0, leading: 59, bottom: 21, trailing: 59)

        let insets = pageSafeAreaInsets(windowInsets, pageInnerSide: .right, layoutDirection: .leftToRight)

        XCTAssertEqual(insets, EdgeInsets(top: 0, leading: 59, bottom: 21, trailing: 0))
    }

    func test_withoutInnerSide_keepsTheWindowInsets() {
        let insets = pageSafeAreaInsets(rightToLeftInsets, pageInnerSide: nil, layoutDirection: .rightToLeft)

        XCTAssertEqual(insets, rightToLeftInsets)
    }

    func test_pageInsideSafeArea_dropsTheWindowInsets() {
        let insets = pageSafeAreaInsets(
            leftToRightInsets,
            isPageInsideSafeArea: true,
            pageInnerSide: nil,
            layoutDirection: .leftToRight
        )

        XCTAssertEqual(insets, .zero)
    }

    /// The verse sheet's text was inset by the safe area twice: by its layout and by its readable insets.
    @MainActor
    func test_pageInsideSafeArea_insetsTextLikeAPageThatIgnoresTheSafeArea() async {
        let frames = TextFrames()
        let pages = ZStack {
            page { frames.ignoringSafeArea = $0 }
                .ignoresSafeArea()
            page { frames.insideSafeArea = $0 }
                .pageInsideSafeArea()
        }
        let controller = UIHostingController(rootView: pages)
        let window = SafeAreaWindow(frame: CGRect(x: 0, y: 0, width: 844, height: 390))
        defer { window.isHidden = true }
        window.rootViewController = controller
        // The page that ignores the safe area moves once the window's insets are read.
        let expected = 59 + ContentDimension.spacing ... 844 - 84 - ContentDimension.spacing
        let insetsRead = expectation(description: "Window's insets read")
        insetsRead.assertForOverFulfill = false
        frames.onChange = { if frames.ignoringSafeArea == expected { insetsRead.fulfill() } }
        window.makeKeyAndVisible()
        await fulfillment(of: [insetsRead], timeout: 5)
        window.layoutIfNeeded()

        XCTAssertEqual(frames.ignoringSafeArea, expected)
        XCTAssertEqual(frames.insideSafeArea, expected)
    }

    // MARK: Private

    private func page(onTextFrameChanged: @escaping (ClosedRange<CGFloat>) -> Void) -> some View {
        Color.clear
            .onGlobalFrameChanged { onTextFrameChanged($0.minX ... $0.maxX) }
            .readableInsetsPadding(.horizontal)
            .populateReadableInsets()
    }

    private func pageSafeAreaInsets(
        _ windowSafeAreaInsets: EdgeInsets,
        isPageInsideSafeArea: Bool = false,
        pageInnerSide: PageInnerSide?,
        layoutDirection: LayoutDirection
    ) -> EdgeInsets {
        ReadableInsetsModifier.pageSafeAreaInsets(
            windowSafeAreaInsets: windowSafeAreaInsets,
            isPageInsideSafeArea: isPageInsideSafeArea,
            pageInnerSide: pageInnerSide,
            layoutDirection: layoutDirection
        )
    }
}

/// The horizontal extents of the pages' text in the window.
private final class TextFrames {
    var onChange: (() -> Void)?

    var ignoringSafeArea: ClosedRange<CGFloat>? {
        didSet { onChange?() }
    }

    var insideSafeArea: ClosedRange<CGFloat>? {
        didSet { onChange?() }
    }
}

/// A window with a side safe area, which a test's window doesn't have.
private final class SafeAreaWindow: UIWindow {
    override var safeAreaInsets: UIEdgeInsets {
        UIEdgeInsets(top: 0, left: 59, bottom: 21, right: 84)
    }
}
