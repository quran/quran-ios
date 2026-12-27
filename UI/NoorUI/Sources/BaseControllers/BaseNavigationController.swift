//
//  BaseNavigationController.swift
//  Quran
//
//  Created by Mohamed Afifi on 4/20/16.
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

@MainActor
public protocol ForcedNavigationBarVisibilityController {
    var navigationBarHidden: Bool { get }
}

open class BaseNavigationController: UINavigationController {
    // MARK: Open

    override open var supportedInterfaceOrientations: UIInterfaceOrientationMask {
        topViewController?.supportedInterfaceOrientations ?? super.supportedInterfaceOrientations
    }

    @available(iOS 27.1, *)
    override open var preferredVerticalBarBehavior: UIVerticalBarBehavior {
        disablesVerticalBar ? .disabled : super.preferredVerticalBarBehavior
    }

    @available(iOS 27.1, *)
    override open var childForPreferredVerticalBarBehavior: UIViewController? {
        disablesVerticalBar ? nil : super.childForPreferredVerticalBarBehavior
    }

    // MARK: Public

    /// Keeps the bar items in horizontal bars where iPhone Duo would use its vertical bar, whatever the top screen
    /// prefers. Set it before presenting.
    public var disablesVerticalBar = false

    override public var shouldAutorotate: Bool {
        topViewController?.shouldAutorotate ?? super.shouldAutorotate
    }

    override public var prefersStatusBarHidden: Bool {
        topViewController?.prefersStatusBarHidden ?? super.prefersStatusBarHidden
    }

    /// The top screen picks the status bar style, so one like the reader can match its own background.
    override public var childForStatusBarStyle: UIViewController? {
        topViewController
    }

    override public func setNavigationBarHidden(_ hidden: Bool, animated: Bool) {
        if let vc = topViewController as? ForcedNavigationBarVisibilityController {
            super.setNavigationBarHidden(vc.navigationBarHidden, animated: animated)
        } else {
            super.setNavigationBarHidden(hidden, animated: animated)
        }
    }
}
