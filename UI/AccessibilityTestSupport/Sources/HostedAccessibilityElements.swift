//
//  HostedAccessibilityElements.swift
//

import SwiftUI
import UIKit

/// A SwiftUI view in a window, to read what VoiceOver reads. Elements inside a scroll view aren't exposed to tests.
@MainActor
public final class HostedAccessibilityElements {
    // MARK: Lifecycle

    public init(_ view: some View, width: CGFloat = 390) {
        SimulatorAccessibility.enable()
        window = UIWindow(frame: CGRect(x: 0, y: 0, width: width, height: 844))
        window.rootViewController = UIHostingController(rootView: view)
        window.makeKeyAndVisible()
        window.layoutIfNeeded()
    }

    // MARK: Public

    public let window: UIWindow

    public var elements: [NSObject] { elements(in: window) }

    public func close() {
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
