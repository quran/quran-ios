//
//  SheetHostingController.swift
//

import SwiftUI

/// Hosts a sheet's content without the hosting view's solid background, which hides the sheet's Liquid Glass.
/// Before iOS 26 sheets have no glass, so the background stays.
open class SheetHostingController<Content: View>: UIHostingController<Content> {
    // MARK: Open

    override open func viewDidLoad() {
        super.viewDidLoad()
        if #available(iOS 26.0, *) {
            view.backgroundColor = nil
        }
    }
}
