//
//  ProminentRoundedButton.swift
//
//

import SwiftUI
import UIx

public struct ProminentRoundedButton: View {
    @ScaledMetric private var cornerRadius = Dimensions.cornerRadius
    @ScaledMetric private var verticalPadding = 10.0
    @Environment(\.isEnabled) private var isEnabled

    let label: String
    let image: NoorSystemImage?
    let isCapsule: Bool
    let tapPolicy: AsyncTapPolicy
    let action: AsyncAction

    /// - Parameter isCapsule: A capsule also keeps its label readable while disabled.
    public init(
        label: String,
        image: NoorSystemImage? = nil,
        isCapsule: Bool = false,
        tapPolicy: AsyncTapPolicy = .cancelPrevious,
        action: @escaping AsyncAction
    ) {
        self.label = label
        self.image = image
        self.isCapsule = isCapsule
        self.tapPolicy = tapPolicy
        self.action = action
    }

    public var body: some View {
        if isCapsule {
            // The plain style would also fade the label, which then can't be read on the faded background.
            button.buttonStyle(CustomButtonStyle { $0.label.opacity($0.isPressed ? 0.7 : 1) })
        } else {
            button.buttonStyle(.plain)
        }
    }

    private var button: some View {
        AsyncButton(tapPolicy: tapPolicy, action: action) {
            buttonLabel
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.onAccent)
                .frame(maxWidth: .infinity)
                .padding(.vertical, verticalPadding)
                .background(shape.fill(Color.accentColor).opacity(isCapsule && !isEnabled ? 0.35 : 1))
        }
    }

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: isCapsule ? .infinity : cornerRadius, style: .continuous)
    }

    @ViewBuilder
    private var buttonLabel: some View {
        if let image {
            Label {
                Text(label)
            } icon: {
                image.image
            }
        } else {
            Text(label)
        }
    }
}
