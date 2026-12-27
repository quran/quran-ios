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

    // MARK: Private

    private var contentSizeObservation: NSKeyValueObservation?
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

    /// Opens `presented` without an arrow, below `sourceRect`, or above it when there's only room above, or else over
    /// part of it. It stays there as its content's height changes.
    public func present(
        presenting: UIViewController,
        presented: UIViewController,
        beside sourceRect: CGRect,
        in sourceView: UIView
    ) {
        presented.loadViewIfNeeded()
        let position = { [weak sourceView] (height: CGFloat) in
            sourceView?.popoverCenter(beside: sourceRect, height: height) ?? sourceRect
        }
        contentSizeObservation = presented.observe(\.preferredContentSize) { presented, _ in
            MainActor.assumeIsolated {
                guard let popover = presented.popoverPresentationController else {
                    return
                }
                popover.sourceRect = position(presented.preferredContentSize.height)
                popover.containerView?.setNeedsLayout()
            }
        }
        present(
            presenting: presenting,
            presented: presented,
            pointingTo: sourceView,
            at: position(presented.preferredContentSize.height),
            permittedArrowDirections: []
        )
    }
}

private let popoverSpacing: CGFloat = 8

extension UIView {
    /// The point an arrowless popover of `height` centers on, which UIKit does with its source rect, to sit beside
    /// `rect`.
    func popoverCenter(beside rect: CGRect, height: CGFloat) -> CGRect {
        guard let window else {
            return rect
        }
        let available = window.bounds.inset(by: window.safeAreaInsets).insetBy(dx: 0, dy: popoverSpacing)
        let source = convert(rect, to: window)
        let roomBelow = available.maxY - source.maxY - popoverSpacing
        let roomAbove = source.minY - popoverSpacing - available.minY
        let top = if height <= roomBelow {
            source.maxY + popoverSpacing
        } else if height <= roomAbove {
            source.minY - popoverSpacing - height
        } else if roomBelow >= roomAbove {
            available.maxY - height
        } else {
            available.minY
        }
        return convert(CGRect(x: source.midX, y: top + height / 2, width: 0, height: 0), from: window)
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
