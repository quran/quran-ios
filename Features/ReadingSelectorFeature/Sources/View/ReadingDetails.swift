//
//  ReadingDetails.swift
//
//
//  Created by Mohamed Afifi on 2023-02-14.
//

import Localization
import NoorUI
import SwiftUI

struct ReadingDetails<Value: Hashable, ImageView: View>: View {
    // MARK: Internal

    let reading: ReadingInfo<Value>
    let imageView: ImageView
    let useAction: @MainActor @Sendable () -> Void
    let closeAction: @MainActor @Sendable () -> Void

    var body: some View {
        NavigationView {
            content
                .navigationTitle(reading.title)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    CloseToolbarItem(action: closeAction)
                    ToolbarItem(placement: .principal) { title }
                }
        }
        .navigationViewStyle(.stack)
    }

    // MARK: Private

    /// The system title would cut off the longest titles, such as the Arabic ones, on a 390-point-wide iPhone.
    private var title: some View {
        Text(reading.title)
            .font(.headline)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .accessibilityAddTraits(.isHeader)
    }

    @ViewBuilder
    private var content: some View {
        if #available(iOS 26.0, *) {
            details
                .safeAreaBar(edge: .bottom) { setCurrentMushafButton }
        } else {
            VStack(spacing: 0) {
                details
                setCurrentMushafButton
            }
        }
    }

    private var details: some View {
        ScrollView {
            VStack {
                Text(reading.description)
                    .padding(.top)

                propertiesList
                    .padding(.top)
                    .frame(maxWidth: .infinity, alignment: .leading)

                ReadingImage(imageView: imageView)
                    .padding(.vertical)
            }
            .padding(.horizontal)
        }
    }

    private var propertiesList: some View {
        VStack {
            ForEach(reading.properties, id: \.self) { property in
                HStack(alignment: .top) {
                    switch property.type {
                    case .supports:
                        NoorSystemImage.readingFeatureSupported.image
                            .foregroundColor(Color.accentColor)
                    case .lacks:
                        NoorSystemImage.readingFeatureMissing.image
                            .foregroundColor(Color.red)
                    }
                    Text(property.property)
                    Spacer()
                }
            }
        }
    }

    private var setCurrentMushafButton: some View {
        ProminentRoundedButton(label: l("reading.selector.selectMushaf.long")) {
            useAction()
        }
        .padding()
    }
}

struct ReadingDetails_Previews: PreviewProvider {
    struct Preview: View {
        // MARK: Internal

        let reading: ReadingInfo = ReadingInfoTestData.readings[0]

        var body: some View {
            ReadingDetails(
                reading: reading,
                imageView: imageView,
                useAction: {},
                closeAction: {}
            )
        }

        // MARK: Private

        private var imageView: some View {
            Image(uiImage: UIImage(contentsOfFile: testResourceURL("images/page604.png").absoluteString)!)
                .resizable()
                .aspectRatio(contentMode: .fit)
        }
    }

    // MARK: Internal

    static var previews: some View {
        Preview()
    }
}
