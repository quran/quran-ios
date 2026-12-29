//
//  AddReadingBookmarkViewController.swift
//

import Localization
import NoorUI
import QuranAnnotations
import SwiftUI
import UIKit
import UIx

@MainActor
final class AddReadingBookmarkViewController: SheetHostingController<AddReadingBookmarkView> {
    // MARK: Lifecycle

    init(viewModel: AddReadingBookmarkViewModel) {
        super.init(rootView: AddReadingBookmarkView(viewModel: viewModel, contentHeightChanged: { _ in }))
        rootView = AddReadingBookmarkView(viewModel: viewModel) { [weak self] in
            self?.contentHeightChanged(to: $0)
        }
        configureTitle(place: viewModel.place)
        navigationItem.leftBarButtonItem = NavigationBarButton.close { [weak self] in
            self?.dismiss(animated: true)
        }
    }

    @available(*, unavailable)
    dynamic required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: Internal

    func configureSheet(of navigationController: UINavigationController) {
        navigationController.modalPresentationStyle = .formSheet
        guard let sheet = navigationController.sheetPresentationController else {
            return
        }
        sheet.prefersGrabberVisible = true
        // Otherwise the sheet fills the whole screen on an iPhone in landscape.
        sheet.prefersEdgeAttachedInCompactHeight = true
        sheet.widthFollowsPreferredContentSizeWhenEdgeAttached = true
        updatePreferredContentSize(of: navigationController)
        if #available(iOS 16.0, *) {
            sheet.detents = [.custom { [weak self] context in
                self.map { min($0.sheetHeight, context.maximumDetentValue) }
            }]
        } else {
            sheet.detents = [.medium()]
        }
    }

    /// The title before iOS 26. The bar doesn't grow with the text, so the title doesn't grow past its default size
    /// either: it ended up under the sheet's grabber.
    static func titleView(
        firstLine: String,
        secondLine: String,
        compatibleWith traits: UITraitCollection? = nil
    ) -> TwoLineNavigationTitleView {
        let titleView = TwoLineNavigationTitleView(
            firstLineFont: titleFont(.headline, compatibleWith: traits),
            secondLineFont: titleFont(.footnote, compatibleWith: traits)
        )
        titleView.firstLine = firstLine
        titleView.secondLine = secondLine
        return titleView
    }

    // MARK: Private

    private static let regularWidth: CGFloat = 400

    private var contentHeight: CGFloat = 260

    private var sheetHeight: CGFloat {
        contentHeight + (navigationController?.navigationBar.frame.maxY ?? 0)
    }

    private static func titleFont(
        _ textStyle: UIFont.TextStyle,
        compatibleWith traits: UITraitCollection?
    ) -> UIFont {
        // Only the size changes, to keep Bold Text, which `withSize` drops.
        let maximumTraits = UITraitCollection(traitsFrom: [
            traits ?? .current,
            UITraitCollection(preferredContentSizeCategory: .large),
        ])
        let current = UIFont.preferredFont(forTextStyle: textStyle, compatibleWith: traits)
        let maximum = UIFont.preferredFont(forTextStyle: textStyle, compatibleWith: maximumTraits)
        return current.pointSize <= maximum.pointSize ? current : maximum
    }

    private func contentHeightChanged(to height: CGFloat) {
        guard height > 0, height != contentHeight else {
            return
        }
        contentHeight = height
        navigationController.map(updatePreferredContentSize)
        if #available(iOS 16.0, *) {
            navigationController?.sheetPresentationController?.invalidateDetents()
        }
    }

    /// The size on iPad, where a form sheet floats. An iPhone in landscape uses its width.
    private func updatePreferredContentSize(of navigationController: UINavigationController) {
        navigationController.preferredContentSize = CGSize(width: Self.regularWidth, height: sheetHeight)
    }

    private func configureTitle(place: ReadingBookmarkPlace?) {
        let title = l("bookmarks.reading.new.title")
        guard let place = place?.title else {
            navigationItem.title = title
            return
        }
        if #available(iOS 26.0, *) {
            navigationItem.title = title
            // Not `attributedSubtitle`, whose decorated Arabic sura name VoiceOver can't read.
            let label = UILabel()
            label.attributedText = place.attributedString(
                ofSize: .footnote,
                maximumContentSizeCategory: .extraExtraExtraLarge
            )
            label.textColor = .secondaryLabel
            label.accessibilityLabel = place.accessibilityText
            navigationItem.subtitleView = label
        } else {
            let titleView = Self.titleView(firstLine: title, secondLine: place.accessibilityText)
            titleView.isAccessibilityElement = true
            titleView.accessibilityLabel = [title, place.accessibilityText].joined(separator: l("list.separator.comma"))
            navigationItem.titleView = titleView
        }
    }
}
