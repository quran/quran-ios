//
//  HostedAccessibilityElements.swift
//

import SwiftUI
import UIKit

/// A SwiftUI view in a window, to read what VoiceOver reads. Elements inside a scroll view aren't exposed to tests.
@MainActor
final class HostedAccessibilityElements {
    // MARK: Lifecycle

    init(_ view: some View) {
        window.rootViewController = UIHostingController(rootView: view)
        window.makeKeyAndVisible()
        window.layoutIfNeeded()
    }

    // MARK: Internal

    let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))

    var elements: [NSObject] { elements(in: window) }

    func close() {
        window.isHidden = true
    }

    // MARK: Private

    private func elements(in object: NSObject) -> [NSObject] {
        if object.isAccessibilityElement {
            return [object]
        }
        let children = object.accessibilityElements as? [NSObject] ?? (object as? UIView)?.subviews ?? []
        return children.flatMap { elements(in: $0) }
    }
}
