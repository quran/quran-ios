//
//  PopoverPresenter.swift
//  Quran
//
//  Created by Mohamed Afifi on 6/19/17.
//
//  Quran for iOS is a Quran reading application for iOS.
//  Copyright (C) 2017  Quran.com
//
//  This program is free software: you can redistribute it and/or modify
//  it under the terms of the GNU General Public License as published by
//  the Free Software Foundation, either version 3 of the License, or
//  (at your option) any later version.
//
//  This program is distributed in the hope that it will be useful,
//  but WITHOUT ANY WARRANTY; without even the implied warranty of
//  MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
//  GNU General Public License for more details.
//

import UIKit
import VLogging

@MainActor
public protocol PopoverPresenterDelegate: AnyObject {
    func didDismissPopover()
}

public class PopoverPresenter: NSObject, UIPopoverPresentationControllerDelegate {
    // MARK: Lifecycle

    public init(delegate: PopoverPresenterDelegate?) {
        self.delegate = delegate
    }

    // MARK: Public

    public func popoverPresentationControllerDidDismissPopover(_ popoverPresentationController: UIPopoverPresentationController) {
        delegate?.didDismissPopover()
    }

    public func presentationControllerDidDismiss(_ presentationController: UIPresentationController) {
        delegate?.didDismissPopover()
    }

    // MARK: Internal

    weak var delegate: PopoverPresenterDelegate?
}

extension PopoverPresenter {
    public func present(
        presenting: UIViewController,
        presented: UIViewController,
        pointingTo sourceView: UIView,
        at sourceRect: CGRect,
        permittedArrowDirections: UIPopoverArrowDirection = .any,
        animated: Bool = true,
        completion: (() -> Void)? = nil
    ) {
        presented.modalPresentationStyle = .popover
        presented.popoverPresentationController?.delegate = self
        presented.popoverPresentationController?.sourceView = sourceView
        presented.popoverPresentationController?.sourceRect = sourceRect
        presented.popoverPresentationController?.permittedArrowDirections = permittedArrowDirections
        var stopWatching: () -> Void = {}
        presenting.present(presented, animated: animated) {
            stopWatching()
            completion?()
        }
        stopWatching = PopoverTapOutsideWhileOpening.watch(presented, presentedBy: presenting)
    }

    /// Opens `presented` below `sourceRect`, above it when there's only room above, or else over part of it.
    ///
    /// - Parameter height: The height `presented` will ask for.
    public func present(
        presenting: UIViewController,
        presented: UIViewController,
        below sourceRect: CGRect,
        in sourceView: UIView,
        height: CGFloat
    ) {
        presented.modalPresentationStyle = .popover
        presented.popoverPresentationController?.canOverlapSourceViewRect = true
        present(
            presenting: presenting,
            presented: presented,
            pointingTo: sourceView,
            at: sourceRect,
            permittedArrowDirections: sourceView.popoverArrowDirections(below: sourceRect, height: height)
        )
    }
}

/// UIKit's arrow is 13 points tall and has no public height.
private let popoverArrowHeight: CGFloat = 13

extension UIView {
    /// Only below (an arrow pointing up) when a popover this tall fits there. Offered both directions, UIKit can pick
    /// above even with room below; it handles the other cases, covering part of `rect` when neither side has room.
    func popoverArrowDirections(below rect: CGRect, height: CGFloat) -> UIPopoverArrowDirection {
        guard let window else {
            return [.up, .down]
        }
        let bottom = window.bounds.inset(by: window.safeAreaInsets).maxY
        let hasRoomBelow = convert(rect, to: window).maxY + popoverArrowHeight + height <= bottom
        return hasRoomBelow ? .up : [.up, .down]
    }
}

extension UIViewController {
    public func presentPopover(
        _ presented: UIViewController,
        pointingTo barButtonItem: UIBarButtonItem,
        permittedArrowDirections: UIPopoverArrowDirection = .any,
        animated: Bool = true,
        completion: (() -> Void)? = nil
    ) {
        presentPopover(presented, permittedArrowDirections: permittedArrowDirections, animated: animated, completion: completion) {
            $0.barButtonItem = barButtonItem
        }
    }

    public func presentPopover(
        _ presented: UIViewController,
        pointingTo sourceView: UIView,
        at sourceRect: CGRect,
        permittedArrowDirections: UIPopoverArrowDirection = .any,
        animated: Bool = true,
        completion: (() -> Void)? = nil
    ) {
        presentPopover(presented, permittedArrowDirections: permittedArrowDirections, animated: animated, completion: completion) {
            $0.sourceView = sourceView
            $0.sourceRect = sourceRect
        }
    }

    private func presentPopover(
        _ presented: UIViewController,
        permittedArrowDirections: UIPopoverArrowDirection,
        animated: Bool,
        completion: (() -> Void)?,
        anchor: (UIPopoverPresentationController) -> Void
    ) {
        guard !presentationWouldStartMidTransition(presented) else {
            logger.warning("Dropped presenting popover \(type(of: presented)) during a presentation transition")
            return
        }
        presented.modalPresentationStyle = .popover
        presented.presentationController?.delegate = PhoneAdapativeController.shared
        if let popover = presented.popoverPresentationController {
            anchor(popover)
            popover.permittedArrowDirections = permittedArrowDirections
        }
        var stopWatching: () -> Void = {}
        present(presented, animated: animated) {
            stopWatching()
            completion?()
        }
        stopWatching = PopoverTapOutsideWhileOpening.watch(presented, presentedBy: self)
    }
}
