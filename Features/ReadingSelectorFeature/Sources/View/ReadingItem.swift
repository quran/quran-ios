//
//  ReadingItem.swift
//
//
//  Created by Mohamed Afifi on 2023-02-18.
//

import Localization
import NoorUI
import SwiftUI
import UIx

struct ReadingItem<Value: Hashable, ImageView: View>: View {
    // MARK: Internal

    let reading: ReadingInfo<Value>
    let imageView: ImageView
    let selected: Bool
    let progress: Double?
    let isWaitingForConnection: Bool
    let action: () -> Void

    @ScaledMetric var cornerRadius = Dimensions.cornerRadius

    var body: some View {
        Button(action: action) {
            ZStack(alignment: .topTrailing) {
                SingleAxisGeometryReader { width in
                    HStack {
                        VStack(alignment: .leading) {
                            if let progress {
                                ProgressView(value: progress, total: 1)
                                if isWaitingForConnection {
                                    Text(l("downloading.waiting-for-connection"))
                                        .font(.footnote)
                                }
                            }
                            if !reading.tags.isEmpty {
                                tagsView
                            }
                            titleView
                            descriptionView
                        }
                        .frame(width: width * 0.65)

                        ReadingImage(imageView: imageView)
                    }
                }
                .padding()
                .background(background)
                .padding()

                checkmarkView
            }
            .padding(.horizontal)
        }
        .buttonStyle(.plain)
    }

    // MARK: Private

    private var titleView: some View {
        Text(reading.title)
            .font(.headline)
            .padding(.bottom)
    }

    private var descriptionView: some View {
        Text(reading.description)
            .font(.footnote)
    }

    private var tagsView: some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(reading.tags, id: \.self) { tag in
                NoorTagView(tag)
            }
        }
        .padding(.bottom, 4)
    }

    private var backgroundRectangle: some InsettableShape {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
    }

    private var background: some View {
        backgroundRectangle
            .strokeBorder(selected ? Color.accentColor : .clear, lineWidth: 2)
            .background(backgroundRectangle
                .foregroundColor(Color.secondarySystemGroupedBackground)
            )
            .shadow(radius: 5, x: 0, y: 3)
    }

    @ViewBuilder private var checkmarkView: some View {
        if selected {
            NoorSystemImage.checkmark.image
                .foregroundColor(.onAccent)
                .padding()
                .background(
                    Circle()
                        .foregroundColor(Color.accentColor)
                        .shadow(radius: 3)
                )
        }
    }
}
