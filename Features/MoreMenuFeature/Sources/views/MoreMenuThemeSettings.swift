//
//  MoreMenuThemeSettings.swift
//  QuranEngine
//
//  Created by Mohamed Afifi on 2025-03-25.
//

import Combine
import Localization
import NoorUI
import QuranText
import SwiftUI
import UIx

/// Hosts the theme settings in a sheet as tall as its content.
///
/// Changing the detents while the theme or the text size relays out the content crashed `_UISheetInteraction`.
/// So the height doesn't follow the live content: it is measured apart from it, when the sheet appears and when
/// its size or the system text size changes.
final class ThemeSettingsController: UIHostingController<MoreMenuThemeSettingsView> {
    // MARK: Lifecycle

    /// - Parameter openTextSizeHelp: Opens the help page about text size. With it, the sheet says where text
    ///   size is when its size rows are hidden, as in Arabic view.
    init(showFontSize: Bool, showArabicFontSize: Bool, openTextSizeHelp: (() -> Void)? = nil) {
        super.init(rootView: MoreMenuThemeSettingsView(
            viewModel: MoreMenuThemeSettingsViewModel(),
            showFontSize: showFontSize,
            showArabicFontSize: showArabicFontSize,
            openTextSizeHelp: openTextSizeHelp
        ))
        navigationItem.title = l("menu.theme_settings")
        navigationItem.leftBarButtonItem = NavigationBarButton.close { [weak self] in
            self?.dismiss(animated: true)
        }
    }

    @available(*, unavailable)
    dynamic required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: Internal

    static func initialDetent(for contentSizeCategory: UIContentSizeCategory) -> UISheetPresentationController.Detent.Identifier {
        contentSizeCategory.isAccessibilityCategory ? .large : .medium
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = nil
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        view.backgroundColor = nil
    }

    override func viewIsAppearing(_ animated: Bool) {
        super.viewIsAppearing(animated)
        isLaidOut = true
        updateSheetSize(animated: false)
    }

    override func willTransition(to newCollection: UITraitCollection, with coordinator: UIViewControllerTransitionCoordinator) {
        super.willTransition(to: newCollection, with: coordinator)
        // A new appearance gets here too.
        guard isLaidOut, let window = view.window,
              newCollection.verticalSizeClass != traitCollection.verticalSizeClass
        else {
            return
        }
        // Before the rotation lays out the sheet, so it rotates to its new width.
        let isCompactHeight = newCollection.verticalSizeClass == .compact
        apply(SheetSize(
            height: sheetSize.height,
            preferredWidth: isCompactHeight ? window.bounds.size.shorterSide : floatingWidth
        ))
    }

    override func viewWillTransition(to size: CGSize, with coordinator: UIViewControllerTransitionCoordinator) {
        super.viewWillTransition(to: size, with: coordinator)
        isTransitioning = true
        // The sheet has its new width and bar only once the transition ends.
        coordinator.animate(alongsideTransition: nil) { [weak self] _ in
            self?.isTransitioning = false
            self?.updateSheetSize(animated: true)
        }
    }

    /// Moving iPhone Duo's hinge can change the sheet's width without a transition.
    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        guard hasNewWidth, !isUpdateScheduled else {
            return
        }
        isUpdateScheduled = true
        // The detents can't change during the layout. By the time this runs, a transition may have started or the
        // width may be back.
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            isUpdateScheduled = false
            if hasNewWidth {
                updateSheetSize(animated: true)
            }
        }
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.preferredContentSizeCategory != previousTraitCollection?.preferredContentSizeCategory {
            updateSheetSize(animated: false)
        }
    }

    /// The sheet to present from `presenter`, whose size and text size give the sheet its height upfront.
    func sheet(presentedFrom presenter: UIViewController) -> UINavigationController {
        let navigationController = ThemeSettingsNavigationController(rootViewController: self)
        navigationController.modalPresentationStyle = .formSheet
        guard let sheet = navigationController.sheetPresentationController else {
            return navigationController
        }
        sheet.prefersGrabberVisible = true
        sheet.prefersEdgeAttachedInCompactHeight = true
        sheet.widthFollowsPreferredContentSizeWhenEdgeAttached = true
        // Keep the SwiftUI scroll view and the sheet's detent gesture independent.
        // UIKit otherwise adjusts the scroll view from _UISheetInteraction while
        // live theme changes are relaying out that same scroll view.
        sheet.prefersScrollingExpandsWhenScrolledToEdge = false

        let traits = presenter.traitCollection
        let presenterSize = presenter.view.bounds.size
        let compactHeightWidth = traits.verticalSizeClass == .compact ? presenterSize.shorterSide : nil
        navigationController.loadViewIfNeeded()
        apply(SheetSize(
            height: navigationController.navigationBar.frame.maxY + rootView.contentHeight(
                width: compactHeightWidth ?? presenterSize.width,
                contentSizeCategory: traits.preferredContentSizeCategory
            ),
            preferredWidth: compactHeightWidth
        ))

        if #available(iOS 16.0, *) {
            sheet.detents = [.custom { [weak self] context in
                min(self?.sheetSize.height ?? .infinity, context.maximumDetentValue)
            }]
        } else {
            sheet.detents = [.medium(), .large()]
            sheet.selectedDetentIdentifier = Self.initialDetent(for: traits.preferredContentSizeCategory)
        }
        return navigationController
    }

    // MARK: Private

    private struct SheetSize: Equatable {
        /// Leaves out the bottom safe area, as detents do.
        var height: CGFloat = 0
        /// Nil leaves the width to the system.
        var preferredWidth: CGFloat?
    }

    private var sheetSize = SheetSize()
    /// The system's width for a floating sheet, like on iPad. Kept while the window is too narrow for one, so the
    /// sheet gets it back.
    private var floatingWidth: CGFloat?
    private var isLaidOut = false
    private var isTransitioning = false
    private var isUpdateScheduled = false
    /// The content's width when the sheet was last measured.
    private var measuredWidth: CGFloat = 0

    private var contentWidth: CGFloat {
        view.bounds.width - view.safeAreaInsets.left - view.safeAreaInsets.right
    }

    /// Whether the width changed, other than in a transition, which measures the sheet when it ends.
    private var hasNewWidth: Bool {
        isLaidOut && !isTransitioning && contentWidth != measuredWidth
    }

    private func updateSheetSize(animated: Bool) {
        guard isLaidOut, let window = view.window else {
            return
        }
        // The sheet's own size classes are compact even when it floats.
        let traits = window.traitCollection
        let isCompactHeight = traits.verticalSizeClass == .compact
        if floatingWidth == nil, traits.horizontalSizeClass == .regular, !isCompactHeight {
            floatingWidth = view.bounds.width
        }
        measuredWidth = contentWidth
        let size = SheetSize(
            height: view.safeAreaInsets.top + rootView.contentHeight(
                width: measuredWidth,
                contentSizeCategory: traitCollection.preferredContentSizeCategory
            ),
            preferredWidth: isCompactHeight ? window.bounds.size.shorterSide : floatingWidth
        )
        guard size != sheetSize else {
            return
        }
        if animated, let sheet = navigationController?.sheetPresentationController {
            sheet.animateChanges { apply(size) }
        } else {
            apply(size)
        }
    }

    private func apply(_ size: SheetSize) {
        guard let navigationController, size != sheetSize else {
            return
        }
        let heightChanged = size.height != sheetSize.height
        sheetSize = size
        // The navigation controller adds its bar's height to the size it's given.
        let barHeight = navigationController.navigationBar.frame.height
        navigationController.preferredContentSize = size.preferredWidth.map {
            CGSize(width: $0, height: size.height - barHeight)
        } ?? .zero
        if #available(iOS 16.0, *), heightChanged {
            navigationController.sheetPresentationController?.invalidateDetents()
        }
    }
}

/// Keeps the title and Close in a horizontal bar, since iPhone Duo's vertical bar would push the content off-center.
private final class ThemeSettingsNavigationController: BaseNavigationController {
    @available(iOS 27.1, *)
    override var preferredVerticalBarBehavior: UIVerticalBarBehavior {
        .disabled
    }

    @available(iOS 27.1, *)
    override var childForPreferredVerticalBarBehavior: UIViewController? {
        nil
    }
}

private extension CGSize {
    /// The width in portrait, so a sheet opened in landscape matches one rotated into it.
    var shorterSide: CGFloat { min(width, height) }
}

struct MoreMenuThemeSettingsMenuItem: View {
    let showFontSize: Bool
    let showArabicFontSize: Bool
    let openTextSizeHelp: (() -> Void)?

    @Environment(\.navigator) private var navigator
    @State private var viewController: UIViewController?

    var body: some View {
        Button {
            // capture the window before dismissing
            let window = viewController?.view.window
            navigator?.dismiss {
                guard let presenter = window?.rootViewController?.deepPresentedViewController() else {
                    return
                }
                let controller = ThemeSettingsController(
                    showFontSize: showFontSize,
                    showArabicFontSize: showArabicFontSize,
                    openTextSizeHelp: openTextSizeHelp
                )
                presenter.present(controller.sheet(presentedFrom: presenter), animated: true)
            }
        } label: {
            NoorListItem(
                title: .text(l("menu.theme_settings")),
                accessory: .disclosureIndicator
            )
            .padding()
            .contentShape(Rectangle())
        }
        .buttonStyle(BackgroundHighlightingStyle())
        UIViewControllerReader(viewController: $viewController)
    }
}

private struct SectionHeader: View {
    let header: String
    var body: some View {
        Text(header)
            .font(.headline)
            .accessibilityAddTraits(.isHeader)
    }
}

private struct AppearanceModeSelectorButton: View {
    @Binding var selectedAppearance: AppearanceMode
    var body: some View {
        DropdownButton(
            title: l("theme.appearance"),
            items: AppearanceMode.allCases,
            selectedItem: $selectedAppearance,
            value: selectedAppearance.localizedName
        ) { appearance in
            Label(appearance.localizedName, systemImage: appearance.systemImage.rawValue)
        }
    }
}

private struct FontSizeView: View {
    let label: String
    let labelWidth: CGFloat
    @Binding var size: FontSize
    @Binding var labelSize: CGSize

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading) {
                Text(label)
                FontSizeStepper(label: label, fontSize: $size)
            }
        } else {
            HStack(spacing: 30) {
                Text(label)
                    .fixedSize()
                    .onSizeChange {
                        labelSize = $0
                    }
                    .frame(width: labelWidth, alignment: .leading)

                FontSizeStepper(label: label, fontSize: $size)
            }
        }
    }
}

struct MoreMenuThemeSettingsView: View {
    let viewModel: MoreMenuThemeSettingsViewModel
    let showFontSize: Bool
    let showArabicFontSize: Bool
    var openTextSizeHelp: (() -> Void)?

    var body: some View {
        ScrollView {
            content
        }
        .themeSettingsBackground()
    }

    /// The height that shows everything without scrolling.
    func contentHeight(width: CGFloat, contentSizeCategory: UIContentSizeCategory) -> CGFloat {
        let content = content
            .environment(\.dynamicTypeSize, DynamicTypeSize(contentSizeCategory) ?? .large)
        return UIHostingController(rootView: content)
            .sizeThatFits(in: CGSize(width: width, height: .greatestFiniteMagnitude))
            .height
    }

    private var content: some View {
        MoreMenuThemeSettingsContent(
            viewModel: viewModel,
            showFontSize: showFontSize,
            showArabicFontSize: showArabicFontSize,
            openTextSizeHelp: openTextSizeHelp
        )
    }
}

private struct MoreMenuThemeSettingsContent: View {
    @ObservedObject var viewModel: MoreMenuThemeSettingsViewModel

    let showFontSize: Bool
    let showArabicFontSize: Bool
    let openTextSizeHelp: (() -> Void)?

    @State private var arabicLabelSize: CGSize = .zero
    @State private var translationLabelSize: CGSize = .zero
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// Leaves room for the font size stepper's level dots, which show below the stepper.
    @ScaledMetric var fontSizeRowSpacing = 22.0
    @ScaledMetric var textSizeHintTopPadding = 8.0

    var fontSizeLabelWidth: CGFloat {
        max(arabicLabelSize.width, translationLabelSize.width)
    }

    var body: some View {
        VStack {
            if showFontSize {
                VStack(spacing: fontSizeRowSpacing) {
                    if showArabicFontSize {
                        FontSizeView(
                            label: l("menu.arabicFontSize"),
                            labelWidth: fontSizeLabelWidth,
                            size: $viewModel.arabicFontSize,
                            labelSize: $arabicLabelSize
                        )
                    }

                    FontSizeView(
                        label: l("menu.translationFontSize"),
                        labelWidth: fontSizeLabelWidth,
                        size: $viewModel.translationFontSize,
                        labelSize: $translationLabelSize
                    )

                    // Inside the font size stack, so the last stepper's dots stay clear of the line.
                    // The content is already padded, so the line spans it like the rows do.
                    NoorMenuGroupSeparator(insetsHorizontally: false)
                }
            }

            VStack(spacing: 0) {
                if dynamicTypeSize.isAccessibilitySize {
                    VStack(alignment: .leading) {
                        SectionHeader(header: l("theme.styles"))
                        AppearanceModeSelectorButton(selectedAppearance: $viewModel.appearanceMode)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    HStack {
                        SectionHeader(header: l("theme.styles"))
                        Spacer()

                        AppearanceModeSelectorButton(selectedAppearance: $viewModel.appearanceMode)
                    }
                }

                ThemeStyleSelector(selectedStyle: $viewModel.themeStyle)
            }

            // People open this sheet to make the text bigger. Where the size rows are hidden, say where they are.
            if !showFontSize, let openTextSizeHelp {
                NoorLinkedText(
                    lFormat("menu.theme_settings.text-size-hint", l("menu.translation")),
                    link: NoorTextLink(l("link.learn-more"), action: openTextSizeHelp)
                )
                .font(.footnote)
                .foregroundStyle(Color.secondaryLabel)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, textSizeHintTopPadding)
            }
        }
        .padding()
    }
}

private extension View {
    /// From iOS 26, the content sits on the sheet's own Liquid Glass.
    @ViewBuilder
    func themeSettingsBackground() -> some View {
        if #available(iOS 26.0, *) {
            self
        } else {
            background(.thickMaterial)
        }
    }
}

#Preview {
    VStack {
        Section {
            MoreMenuThemeSettingsMenuItem(showFontSize: true, showArabicFontSize: true, openTextSizeHelp: nil)
        }

        MoreMenuThemeSettingsView(
            viewModel: MoreMenuThemeSettingsViewModel(),
            showFontSize: false,
            showArabicFontSize: true
        )
    }
}
