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

final class ThemeSettingsController<V: View>: UIHostingController<V> {
    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = nil

        if let sheetPresentationController {
            sheetPresentationController.prefersGrabberVisible = true
            sheetPresentationController.prefersEdgeAttachedInCompactHeight = true
            sheetPresentationController.widthFollowsPreferredContentSizeWhenEdgeAttached = true
            sheetPresentationController.detents = [.medium(), .large()]
            // At accessibility text sizes the content far outgrows the medium detent. The sheet isn't in a window
            // yet, so its presenter has the text size.
            let traits = presentingViewController?.traitCollection ?? traitCollection
            sheetPresentationController.selectedDetentIdentifier = Self.initialDetent(for: traits.preferredContentSizeCategory)

            // Keep the SwiftUI scroll view and the sheet's detent gesture independent.
            // UIKit otherwise adjusts the scroll view from _UISheetInteraction while
            // live theme changes are relaying out that same scroll view.
            sheetPresentationController.prefersScrollingExpandsWhenScrolledToEdge = false
        }
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        view.backgroundColor = nil
    }

    override func preferredContentSizeDidChange(forChildContentContainer container: UIContentContainer) {
        super.preferredContentSizeDidChange(forChildContentContainer: container)
        preferredContentSize = container.preferredContentSize
    }

    static func initialDetent(for contentSizeCategory: UIContentSizeCategory) -> UISheetPresentationController.Detent.Identifier {
        contentSizeCategory.isAccessibilityCategory ? .large : .medium
    }
}

struct MoreMenuThemeSettingsMenuItem: View {
    let showFontSize: Bool
    let showArabicFontSize: Bool

    @Environment(\.navigator) private var navigator
    @State private var viewController: UIViewController?

    var body: some View {
        Button {
            // capture the window before dismissing
            let window = viewController?.view.window
            navigator?.dismiss {
                let controller = ThemeSettingsController(rootView: themeSettingsView())
                controller.modalPresentationStyle = .formSheet

                let parentVC = window?.rootViewController?.deepPresentedViewController()
                parentVC?.present(controller, animated: true)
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

    private func themeSettingsView() -> some View {
        MoreMenuThemeSettingsView(showFontSize: showFontSize, showArabicFontSize: showArabicFontSize)
    }
}

private struct SectionHeader: View {
    let header: String
    var body: some View {
        Text(header)
            .font(.headline)
    }
}

private struct AppearanceModeSelectorButton: View {
    @Binding var selectedAppearance: AppearanceMode
    var body: some View {
        DropdownButton(items: AppearanceMode.allCases, selectedItem: $selectedAppearance) { appearance in
            Label(appearance.localizedName, systemImage: appearance.systemImage.rawValue)
        }
    }
}

private struct FontSizeView: View {
    let label: String
    let labelWidth: CGFloat
    var followsSystemSize = false
    @Binding var size: FontSize
    @Binding var labelSize: CGSize

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading) {
                Text(label)
                FontSizeStepper(fontSize: $size, followsSystemSize: followsSystemSize)
            }
        } else {
            HStack(spacing: 30) {
                Text(label)
                    .fixedSize()
                    .onSizeChange {
                        labelSize = $0
                    }
                    .frame(width: labelWidth, alignment: .leading)

                FontSizeStepper(fontSize: $size, followsSystemSize: followsSystemSize)
            }
        }
    }
}

private struct MoreMenuThemeSettingsView: View {
    @StateObject var viewModel = MoreMenuThemeSettingsViewModel()

    let showFontSize: Bool
    let showArabicFontSize: Bool

    @State private var arabicLabelSize: CGSize = .zero
    @State private var translationLabelSize: CGSize = .zero
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// Leaves room for the font size stepper's level dots, which show below the stepper.
    @ScaledMetric var fontSizeRowSpacing = 22.0

    var fontSizeLabelWidth: CGFloat {
        max(arabicLabelSize.width, translationLabelSize.width)
    }

    var body: some View {
        PreferredContentSizeMatchesScrollView {
            ScrollView {
                VStack {
                    HStack {
                        Text(l("menu.theme_settings"))
                            .font(.title)
                            .fontWeight(.semibold)
                        Spacer()
                        CloseButton()
                    }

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
                                followsSystemSize: true,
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
                }
                .padding()
            }
        }
        .themeSettingsBackground()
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
            MoreMenuThemeSettingsMenuItem(showFontSize: true, showArabicFontSize: true)
        }

        MoreMenuThemeSettingsView(showFontSize: false, showArabicFontSize: true)
    }
}
