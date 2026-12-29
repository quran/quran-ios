import NoorUI
import QuranText
import SwiftUI
import XCTest
@testable import MoreMenuFeature

@MainActor
final class ThemeSettingsControllerTests: XCTestCase {
    // MARK: Internal

    override func setUp() async throws {
        let viewModel = MoreMenuThemeSettingsViewModel()
        savedThemeStyle = viewModel.themeStyle
        savedAppearanceMode = viewModel.appearanceMode
        savedArabicFontSize = viewModel.arabicFontSize
        savedTranslationFontSize = viewModel.translationFontSize
    }

    override func tearDown() async throws {
        window?.isHidden = true
        window = nil
        let viewModel = MoreMenuThemeSettingsViewModel()
        viewModel.themeStyle = savedThemeStyle
        viewModel.appearanceMode = savedAppearanceMode
        viewModel.arabicFontSize = savedArabicFontSize
        viewModel.translationFontSize = savedTranslationFontSize
    }

    func testSheetContentScrollDoesNotDriveDetentInteraction() throws {
        let sheet = try XCTUnwrap(makeSheet().sheetPresentationController)
        XCTAssertFalse(sheet.prefersScrollingExpandsWhenScrolledToEdge)
    }

    /// Before iOS 16, which has no custom detents.
    func testAccessibilityTextSizesOpenTheSheetFullHeight() {
        typealias Controller = ThemeSettingsController
        XCTAssertEqual(Controller.initialDetent(for: .large), .medium)
        XCTAssertEqual(Controller.initialDetent(for: .extraExtraExtraLarge), .medium)
        XCTAssertEqual(Controller.initialDetent(for: .accessibilityMedium), .large)
        XCTAssertEqual(Controller.initialDetent(for: .accessibilityExtraExtraExtraLarge), .large)
    }

    func testSheetHeight_beforePresenting_coversTheContentWithTextSizes() throws {
        guard #available(iOS 17.0, *) else { throw XCTSkip("Trait overrides need iOS 17") }
        let sheet = makeSheet()
        // The window adds its status bar later, which a sheet doesn't have.
        let heightBelowBar = try sheetHeight(sheet) - sheet.navigationBar.frame.maxY

        show(sheet)

        XCTAssertEqual(heightBelowBar, try scrollContentHeight(sheet), accuracy: 0.5)
        XCTAssertEqual(try sheetHeight(sheet), try fullHeight(sheet), accuracy: 0.5)
    }

    func testSheetHeight_withoutTextSizes_isShorter() throws {
        guard #available(iOS 17.0, *) else { throw XCTSkip("Trait overrides need iOS 17") }
        XCTAssertLessThan(try sheetHeight(makeSheet(showFontSize: false)), try sheetHeight(makeSheet()))
    }

    /// Changing the detents while the content relays out crashed `_UISheetInteraction`.
    func testSheetSize_staysWhenTheSettingsChange() throws {
        guard #available(iOS 17.0, *) else { throw XCTSkip("Trait overrides need iOS 17") }
        let sheet = makeSheet()
        show(sheet)
        let height = try sheetHeight(sheet)
        let preferredContentSize = sheet.preferredContentSize
        let viewModel = try XCTUnwrap(sheet.viewControllers.first as? ThemeSettingsController).rootView.viewModel

        for style in [ThemeStyle.quiet, .calm, .focus] {
            viewModel.themeStyle = style
            settle()
            XCTAssertEqual(try sheetHeight(sheet), height, "\(style)")
        }
        for mode in AppearanceMode.allCases {
            viewModel.appearanceMode = mode
            settle()
            XCTAssertEqual(try sheetHeight(sheet), height, "\(mode)")
        }
        viewModel.arabicFontSize = .xSmall
        viewModel.translationFontSize = .xxLarge
        settle()
        XCTAssertEqual(try sheetHeight(sheet), height)
        XCTAssertEqual(sheet.preferredContentSize, preferredContentSize)
    }

    /// In landscape, a lone medium detent was inactive, which crashed.
    func testSheetHeight_inCompactHeight_isTheAvailableHeight() throws {
        guard #available(iOS 17.0, *) else { throw XCTSkip("Trait overrides need iOS 17") }
        let sheet = makeSheet(size: landscape, isCompactHeight: true)
        XCTAssertEqual(try sheetHeight(sheet, available: 200, isCompactHeight: true), 200)
    }

    func testPreferredWidth_openedInLandscape_isThePortraitWidth() throws {
        guard #available(iOS 17.0, *) else { throw XCTSkip("Trait overrides need iOS 17") }
        let sheet = makeSheet(size: landscape, isCompactHeight: true)
        XCTAssertEqual(sheet.preferredContentSize.width, iPhone.width)

        show(sheet, size: landscape, horizontal: .compact, vertical: .compact)
        XCTAssertEqual(sheet.preferredContentSize.width, iPhone.width)
    }

    func testPreferredWidth_rotatedToLandscape_isThePortraitWidthBeforeTheRotation() throws {
        guard #available(iOS 17.0, *) else { throw XCTSkip("Trait overrides need iOS 17") }
        let sheet = makeSheet()
        show(sheet)

        try resizeWindow(to: landscape, vertical: .compact) {
            XCTAssertEqual(sheet.preferredContentSize.width, iPhone.width)
        }
        XCTAssertEqual(sheet.preferredContentSize.width, iPhone.width)

        try resizeWindow(to: iPhone)
        XCTAssertEqual(sheet.preferredContentSize.width, 0)
    }

    func testSheetHeight_growsWithTheSystemTextSize() throws {
        guard #available(iOS 17.0, *) else { throw XCTSkip("Trait overrides need iOS 17") }
        let sheet = makeSheet()
        show(sheet)
        let height = try sheetHeight(sheet)

        window?.traitOverrides.preferredContentSizeCategory = .extraExtraExtraLarge
        settle()

        XCTAssertGreaterThan(try sheetHeight(sheet), height)
        XCTAssertEqual(try sheetHeight(sheet), try fullHeight(sheet), accuracy: 0.5)
    }

    func testSheetHeight_atAccessibilityTextSizes_isTheAvailableHeight() throws {
        guard #available(iOS 17.0, *) else { throw XCTSkip("Trait overrides need iOS 17") }
        let sheet = makeSheet(contentSizeCategory: .accessibilityExtraExtraExtraLarge)
        XCTAssertEqual(try sheetHeight(sheet), availableHeight)
        show(sheet, contentSizeCategory: .accessibilityExtraExtraExtraLarge)
        XCTAssertEqual(try sheetHeight(sheet), availableHeight)
    }

    /// The navigation controller adds its bar to its preferred size, which made the sheet a bar too tall.
    func testPreferredContentSize_floating_fitsTheBarAndTheContent() throws {
        guard #available(iOS 17.0, *) else { throw XCTSkip("Trait overrides need iOS 17") }
        let sheet = makeSheet(size: iPad)
        show(sheet, size: iPad, horizontal: .regular)

        XCTAssertEqual(sheet.preferredContentSize.width, iPad.width)
        XCTAssertEqual(sheet.preferredContentSize.height, try fullHeight(sheet), accuracy: 0.5)
    }

    /// The sheet stayed narrow once its window had been narrow.
    func testPreferredWidth_afterANarrowWindow_isTheFloatingWidth() throws {
        guard #available(iOS 17.0, *) else { throw XCTSkip("Trait overrides need iOS 17") }
        let sheet = makeSheet(size: iPad)
        show(sheet, size: iPad, horizontal: .regular)

        try resizeWindow(to: iPhone, horizontal: .compact)
        XCTAssertEqual(try sheetHeight(sheet), try fullHeight(sheet), accuracy: 0.5)
        XCTAssertEqual(sheet.preferredContentSize.width, iPad.width)

        try resizeWindow(to: iPad, horizontal: .regular)
        XCTAssertEqual(try sheetHeight(sheet), try fullHeight(sheet), accuracy: 0.5)
        XCTAssertEqual(sheet.preferredContentSize.width, iPad.width)
    }

    func testPreferredWidth_openedInANarrowWindow_isLeftToTheSystem() throws {
        guard #available(iOS 17.0, *) else { throw XCTSkip("Trait overrides need iOS 17") }
        let sheet = makeSheet()
        show(sheet)
        XCTAssertEqual(sheet.preferredContentSize.width, 0)

        try resizeWindow(to: iPad, horizontal: .regular)
        XCTAssertEqual(sheet.preferredContentSize.width, iPad.width)
    }

    /// Half opening iPhone Duo cut off the last theme.
    func testSheetHeight_narrowedWithoutATransition_coversTheContent() throws {
        guard #available(iOS 17.0, *) else { throw XCTSkip("Trait overrides need iOS 17") }
        let sheet = makeSheet(size: openDuo)
        show(sheet, size: openDuo, horizontal: .regular)
        let openHeight = try sheetHeight(sheet)

        window?.frame.size = halfOpenDuo
        settle()

        XCTAssertEqual(try sheetHeight(sheet), try fullHeight(sheet), accuracy: 0.5)
        XCTAssertGreaterThan(try sheetHeight(sheet), openHeight)
    }

    /// Fully opening iPhone Duo from half open widens the sheet, which then needs one row of themes.
    func testSheetHeight_widenedWithoutATransition_coversTheContent() throws {
        guard #available(iOS 17.0, *) else { throw XCTSkip("Trait overrides need iOS 17") }
        let sheet = makeSheet(size: halfOpenDuo)
        show(sheet, size: halfOpenDuo, horizontal: .regular)
        let halfOpenHeight = try sheetHeight(sheet)

        window?.frame.size = openDuo
        settle()

        XCTAssertEqual(try sheetHeight(sheet), try fullHeight(sheet), accuracy: 0.5)
        XCTAssertLessThan(try sheetHeight(sheet), halfOpenHeight)
    }

    /// iPhone Duo's sheet is 9 points narrower closed than half open, which fits one theme fewer in a row.
    func testSheetHeight_slightlyNarrowedToFewerColumns_coversTheContent() throws {
        guard #available(iOS 17.0, *) else { throw XCTSkip("Trait overrides need iOS 17") }
        let sheet = makeSheet(size: halfOpenDuo)
        show(sheet, size: halfOpenDuo, horizontal: .regular)
        let halfOpenHeight = try sheetHeight(sheet)

        window?.frame.size.width = 450
        settle()

        XCTAssertEqual(try sheetHeight(sheet), try fullHeight(sheet), accuracy: 0.5)
        XCTAssertGreaterThan(try sheetHeight(sheet), halfOpenHeight + 20)
    }

    /// Closing iPhone Duo lays out the sheet at passing widths, before the transition and in it.
    func testSheetHeight_resizedWithATransition_staysUntilItEnds() throws {
        guard #available(iOS 17.0, *) else { throw XCTSkip("Trait overrides need iOS 17") }
        let sheet = makeSheet(size: openDuo)
        show(sheet, size: openDuo, horizontal: .regular)
        let openHeight = try sheetHeight(sheet)

        window?.frame.size = halfOpenDuo
        window?.layoutIfNeeded()
        try resizeWindow(to: iPhone, beforeCompletion: {
            XCTAssertEqual(try sheetHeight(sheet), openHeight)
        })

        XCTAssertEqual(try sheetHeight(sheet), try fullHeight(sheet), accuracy: 0.5)
        XCTAssertGreaterThan(try sheetHeight(sheet), openHeight)
    }

    func testBar_hasTheTitleAndClose() throws {
        let item = try XCTUnwrap(makeSheet().viewControllers.first).navigationItem
        XCTAssertNotNil(item.title)
        XCTAssertNotNil(item.leftBarButtonItem)
    }

    func testBar_staysHorizontalOnIPhoneDuo() throws {
        guard #available(iOS 27.1, *) else { throw XCTSkip("Vertical bars need iOS 27.1") }
        let sheet = makeSheet()
        XCTAssertEqual(sheet.preferredVerticalBarBehavior, .disabled)
        XCTAssertNil(sheet.childForPreferredVerticalBarBehavior)
    }

    // MARK: Private

    private var savedThemeStyle = ThemeStyle.paper
    private var savedAppearanceMode = AppearanceMode.auto
    private var savedArabicFontSize = FontSize.medium
    private var savedTranslationFontSize = FontSize.medium

    private var window: UIWindow?
    private let iPhone = CGSize(width: 390, height: 844)
    private let landscape = CGSize(width: 844, height: 390)
    private let iPad = CGSize(width: 580, height: 620)
    private let openDuo = CGSize(width: 653, height: 669)
    private let halfOpenDuo = CGSize(width: 459, height: 669)
    private let availableHeight: CGFloat = 750

    private func makeSheet(
        showFontSize: Bool = true,
        size: CGSize? = nil,
        isCompactHeight: Bool = false,
        contentSizeCategory: UIContentSizeCategory = .large
    ) -> UINavigationController {
        let presenter = UIViewController()
        if #available(iOS 17.0, *) {
            presenter.traitOverrides.verticalSizeClass = isCompactHeight ? .compact : .regular
            presenter.traitOverrides.preferredContentSizeCategory = contentSizeCategory
        }
        presenter.view.frame.size = size ?? iPhone
        return ThemeSettingsController(showFontSize: showFontSize, showArabicFontSize: true)
            .sheet(presentedFrom: presenter)
    }

    /// Fills a window with the sheet: tests have no scene, so a presented sheet never lays out.
    @available(iOS 17.0, *)
    private func show(
        _ sheet: UINavigationController,
        size: CGSize? = nil,
        horizontal: UIUserInterfaceSizeClass = .compact,
        vertical: UIUserInterfaceSizeClass = .regular,
        contentSizeCategory: UIContentSizeCategory = .large
    ) {
        let window = UIWindow(frame: CGRect(origin: .zero, size: size ?? iPhone))
        window.traitOverrides.horizontalSizeClass = horizontal
        window.traitOverrides.verticalSizeClass = vertical
        window.traitOverrides.preferredContentSizeCategory = contentSizeCategory
        window.rootViewController = sheet
        window.makeKeyAndVisible()
        self.window = window
        settle()
    }

    /// Resizes the window with the calls UIKit makes for it, since it makes none without a scene.
    @available(iOS 17.0, *)
    private func resizeWindow(
        to size: CGSize,
        horizontal: UIUserInterfaceSizeClass = .compact,
        vertical: UIUserInterfaceSizeClass = .regular,
        midway: () -> Void = {},
        beforeCompletion: () throws -> Void = {}
    ) throws {
        let window = try XCTUnwrap(window)
        let sheet = try XCTUnwrap(window.rootViewController)
        let coordinator = FakeTransitionCoordinator(containerView: window)
        let newTraits = sheet.traitCollection.modifyingTraits {
            $0.horizontalSizeClass = horizontal
            $0.verticalSizeClass = vertical
        }
        sheet.willTransition(to: newTraits, with: coordinator)
        sheet.viewWillTransition(to: size, with: coordinator)
        midway()
        window.traitOverrides.horizontalSizeClass = horizontal
        window.traitOverrides.verticalSizeClass = vertical
        window.frame.size = size
        settle()
        try beforeCompletion()
        coordinator.complete()
        settle()
    }

    private func settle() {
        window?.layoutIfNeeded()
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.1))
    }

    @available(iOS 16.0, *)
    private func sheetHeight(
        _ sheet: UINavigationController,
        available: CGFloat? = nil,
        isCompactHeight: Bool = false
    ) throws -> CGFloat {
        let detents = try XCTUnwrap(sheet.sheetPresentationController).detents
        XCTAssertEqual(detents.count, 1)
        let context = DetentContext(
            containerTraitCollection: UITraitCollection(verticalSizeClass: isCompactHeight ? .compact : .regular),
            maximumDetentValue: available ?? availableHeight
        )
        return try XCTUnwrap(detents.first?.resolvedValue(in: context))
    }

    /// The bar with all the laid out content below it.
    private func fullHeight(_ sheet: UINavigationController) throws -> CGFloat {
        let content = try XCTUnwrap(sheet.viewControllers.first?.view)
        return try content.safeAreaInsets.top + scrollContentHeight(sheet)
    }

    private func scrollContentHeight(_ sheet: UINavigationController) throws -> CGFloat {
        let content = try XCTUnwrap(sheet.viewControllers.first?.view)
        return try XCTUnwrap(content.firstScrollView()).contentSize.height
    }
}

@available(iOS 16.0, *)
private final class DetentContext: NSObject, UISheetPresentationControllerDetentResolutionContext {
    // MARK: Lifecycle

    init(containerTraitCollection: UITraitCollection, maximumDetentValue: CGFloat) {
        self.containerTraitCollection = containerTraitCollection
        self.maximumDetentValue = maximumDetentValue
    }

    // MARK: Internal

    let containerTraitCollection: UITraitCollection
    let maximumDetentValue: CGFloat
}

private final class FakeTransitionCoordinator: NSObject, UIViewControllerTransitionCoordinator {
    // MARK: Lifecycle

    init(containerView: UIView) {
        self.containerView = containerView
    }

    // MARK: Internal

    let containerView: UIView
    let isAnimated = true
    let presentationStyle = UIModalPresentationStyle.none
    let initiallyInteractive = false
    let isInterruptible = false
    let isInteractive = false
    let isCancelled = false
    let transitionDuration: TimeInterval = 0
    let percentComplete: CGFloat = 0
    let completionVelocity: CGFloat = 0
    let completionCurve = UIView.AnimationCurve.linear
    let targetTransform = CGAffineTransform.identity

    func complete() {
        completions.forEach { $0(self) }
        completions = []
    }

    func animate(
        alongsideTransition animation: ((UIViewControllerTransitionCoordinatorContext) -> Void)?,
        completion: ((UIViewControllerTransitionCoordinatorContext) -> Void)? = nil
    ) -> Bool {
        animation?(self)
        if let completion {
            completions.append(completion)
        }
        return true
    }

    func animateAlongsideTransition(
        in view: UIView?,
        animation: ((UIViewControllerTransitionCoordinatorContext) -> Void)?,
        completion: ((UIViewControllerTransitionCoordinatorContext) -> Void)? = nil
    ) -> Bool {
        animate(alongsideTransition: animation, completion: completion)
    }

    func notifyWhenInteractionEnds(_ handler: @escaping (UIViewControllerTransitionCoordinatorContext) -> Void) {}
    func notifyWhenInteractionChanges(_ handler: @escaping (UIViewControllerTransitionCoordinatorContext) -> Void) {}
    func viewController(forKey key: UITransitionContextViewControllerKey) -> UIViewController? {
        nil
    }

    func view(forKey key: UITransitionContextViewKey) -> UIView? {
        nil
    }

    // MARK: Private

    private var completions: [(UIViewControllerTransitionCoordinatorContext) -> Void] = []
}

private extension UIView {
    func firstScrollView() -> UIScrollView? {
        if let scrollView = self as? UIScrollView {
            return scrollView
        }
        return subviews.lazy.compactMap { $0.firstScrollView() }.first
    }
}
