//
//  ConcentricClip.swift
//

import SwiftUI

extension View {
    /// Clips to a rounded rectangle whose corners follow its container's, like a popover's, so each corner near the
    /// container's keeps an even gap to it. Corners away from the container's take `minimumRadius`, as every corner
    /// does before iOS 26.
    func clipShapeConcentric(minimumRadius: CGFloat) -> some View {
        modifier(ConcentricClip(minimumRadius: minimumRadius))
    }
}

private struct ConcentricClip: ViewModifier {
    let minimumRadius: CGFloat

    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content.clipShape(ConcentricRectangle(corners: .concentric(minimum: .fixed(minimumRadius))))
        } else {
            content.clipShape(RoundedRectangle(cornerRadius: minimumRadius, style: .continuous))
        }
    }
}
