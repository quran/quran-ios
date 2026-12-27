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
final class AddReadingBookmarkViewController: UIHostingController<AddReadingBookmarkView> {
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

    override func viewDidLoad() {
        super.viewDidLoad()
        clearBackground()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        clearBackground()
    }

    func configureSheet(of navigationController: UINavigationController) {
        navigationController.modalPresentationStyle = .formSheet
        guard let sheet = navigationController.sheetPresentationController else {
            return
        }
        sheet.prefersGrabberVisible = true
        if #available(iOS 16.0, *) {
            sheet.detents = [.custom { [weak self] context in
                self.map { min($0.sheetHeight, context.maximumDetentValue) }
            }]
        } else {
            sheet.detents = [.medium()]
        }
    }

    // MARK: Private

    private static let regularWidth: CGFloat = 400

    private var contentHeight: CGFloat = 260

    private var sheetHeight: CGFloat {
        contentHeight + (navigationController?.navigationBar.frame.maxY ?? 0)
    }

    /// The hosting view's own background hides the sheet's glass. Earlier versions have no glass to show.
    private func clearBackground() {
        if #available(iOS 26.0, *) {
            view.backgroundColor = nil
        }
    }

    private func contentHeightChanged(to height: CGFloat) {
        guard height > 0, height != contentHeight else {
            return
        }
        contentHeight = height
        // The size on iPad, where a form sheet floats.
        navigationController?.preferredContentSize = CGSize(width: Self.regularWidth, height: sheetHeight)
        if #available(iOS 16.0, *) {
            navigationController?.sheetPresentationController?.invalidateDetents()
        }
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
            let titleView = TwoLineNavigationTitleView(
                firstLineFont: .preferredFont(forTextStyle: .headline),
                secondLineFont: .preferredFont(forTextStyle: .footnote)
            )
            titleView.firstLine = title
            titleView.secondLine = place.accessibilityText
            titleView.isAccessibilityElement = true
            titleView.accessibilityLabel = [title, place.accessibilityText].joined(separator: l("list.separator.comma"))
            navigationItem.titleView = titleView
        }
    }
}
