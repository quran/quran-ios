//
//  UIViewController+CompactHeightSheet.swift
//

import UIKit

extension UIViewController {
    /// Keeps the sheet this view controller is presented in 400 points wide and attached to the bottom edge on an
    /// iPhone in landscape, where a sheet otherwise covers the whole screen.
    ///
    /// Changes nothing in regular height, such as iPhone in portrait and the unfolded iPhone Duo, or on iPad.
    /// Call it once, after setting `modalPresentationStyle` and before presenting. Before iOS 17 it changes that
    /// style to a form sheet on iPhone.
    public func limitSheetWidthInCompactHeight() {
        guard UIDevice.current.userInterfaceIdiom == .phone else {
            return
        }
        guard #available(iOS 17.0, *) else {
            // `prefersPageSizing` doesn't exist yet, and only a form sheet uses the preferred size. It can stay set,
            // since these iPhones ignore it in portrait and iPhone Duo needs a later iOS.
            modalPresentationStyle = .formSheet
            sheetPresentationController?.prefersEdgeAttachedInCompactHeight = true
            sheetPresentationController?.widthFollowsPreferredContentSizeWhenEdgeAttached = true
            preferredContentSize = compactHeightSheetSize
            return
        }
        guard let sheet = sheetPresentationController else {
            return
        }
        sheet.prefersEdgeAttachedInCompactHeight = true
        let prefersPageSizing = sheet.prefersPageSizing
        updateSheetSizing(regularHeightPageSizing: prefersPageSizing)
        registerForTraitChanges([UITraitVerticalSizeClass.self]) { (viewController: Self, _) in
            viewController.updateSheetSizing(regularHeightPageSizing: prefersPageSizing)
        }
    }

    /// Sets these only in compact height, since they'd change the unfolded iPhone Duo's sheet too: the preferred size
    /// makes it narrower, and following a preferred size that isn't set stretches it across the screen.
    @available(iOS 17.0, *)
    private func updateSheetSizing(regularHeightPageSizing: Bool) {
        guard let sheet = sheetPresentationController else {
            return
        }
        let isCompactHeight = traitCollection.verticalSizeClass == .compact
        sheet.widthFollowsPreferredContentSizeWhenEdgeAttached = isCompactHeight
        // Page sizing ignores the preferred size.
        sheet.prefersPageSizing = isCompactHeight ? false : regularHeightPageSizing
        preferredContentSize = isCompactHeight ? compactHeightSheetSize : .zero
    }
}

/// The detents set the height, but UIKit ignores a preferred size without one.
private let compactHeightSheetSize = CGSize(width: 400, height: 400)
