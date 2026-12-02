//
//  HomeViewController.swift
//
//
//  Created by Mohamed Afifi on 2023-07-16.
//

import Localization
import NoorUI
import ReadingSelectorFeature
import SwiftUI
import UIx

final class HomeViewController: UIHostingController<HomeView> {
    // MARK: Lifecycle

    init(viewModel: HomeViewModel, readingSelectorBuilder: ReadingSelectorBuilder) {
        self.viewModel = viewModel
        self.readingSelectorBuilder = readingSelectorBuilder
        super.init(rootView: HomeView(viewModel: viewModel))

        initialize()
    }

    @available(*, unavailable)
    @MainActor
    dynamic required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: Internal

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        updateLargeTitleDisplayMode()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        viewModel.setListVisible(true)
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        viewModel.setListVisible(false)
    }

    // MARK: Private

    private let viewModel: HomeViewModel
    private let readingSelectorBuilder: ReadingSelectorBuilder
    private lazy var segmentedControl = UISegmentedControl(frame: .zero)

    private func initialize() {
        configureSegmentedControl()
        configureNavigationBarButtons()
        if #available(iOS 27.1, *) {
            registerForTraitChanges(
                UITraitCollection.systemTraitsAffectingVerticalBarEdge
            ) { (self: Self, _: UITraitCollection) in
                self.updateLargeTitleDisplayMode()
            }
        }
    }

    /// With a vertical bar, like iPhone Duo's folded screen, the segmented control and the large title share a strip that
    /// scrolls with the list, and going back to Home from a scrolled screen makes UIKit resize it forever. The segmented
    /// control already names the list, so drop the large title there. Choose Mushaf inherits this mode.
    private func updateLargeTitleDisplayMode() {
        navigationItem.largeTitleDisplayMode = traitCollection.hasVerticalBar ? .never : .automatic
    }

    private func configureSegmentedControl() {
        segmentedControl.insertSegment(withTitle: l("home.suras"), at: 0, animated: false)
        segmentedControl.insertSegment(withTitle: l("home.juzs"), at: 1, animated: false)
        segmentedControl.selectedSegmentIndex = viewModel.type.rawValue
        segmentedControl.addTarget(self, action: #selector(segmentChanged), for: .valueChanged)
        navigationItem.titleView = segmentedControl
        padSegments()
        segmentChanged()
    }

    /// Widens every segment beyond its fitted title so the titles don't hug the control's border.
    /// The padding is fixed because segment titles don't scale with Dynamic Type.
    private func padSegments() {
        let horizontalPadding: CGFloat = 12
        let segments = 0 ..< segmentedControl.numberOfSegments
        let fittedWidth = segmentedControl.sizeThatFits(UIView.layoutFittingCompressedSize).width
        let segmentWidth = fittedWidth / CGFloat(segments.count) + 2 * horizontalPadding
        for segment in segments {
            segmentedControl.setWidth(segmentWidth, forSegmentAt: segment)
        }
        segmentedControl.sizeToFit()
    }

    private func configureNavigationBarButtons() {
        navigationItem.rightBarButtonItems = [
            NavigationBarButton.secondary(
                image: .mushafs,
                accessibilityLabel: l("reading.selector.title"),
                glassSymbolScale: .medium
            ) { [weak self] in
                self?.openReadingSelectors()
            },
        ]

        navigationItem.leftBarButtonItem = NavigationBarButton.secondary(
            image: .sortOrder,
            accessibilityLabel: l("home.sort-order.reverse"),
            glassSymbolScale: .medium
        ) { [weak self] in
            self?.viewModel.toggleSurahSortOrder()
        }
    }

    private func openReadingSelectors() {
        let readingSelector = readingSelectorBuilder.build()
        navigationController?.pushViewController(readingSelector, animated: true)
    }

    @objc
    private func segmentChanged() {
        let type = HomeViewType(rawValue: segmentedControl.selectedSegmentIndex) ?? .suras
        switch type {
        case .suras:
            navigationItem.title = l("home.suras")
        case .juzs:
            navigationItem.title = l("home.juzs")
        }
        viewModel.type = type
    }
}
