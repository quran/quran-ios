//
//  TranslationVerseSafeAreaTests.swift
//

import NoorUI
import QuranKit
import QuranResources
import QuranTextKit
import SwiftUI
import TranslationService
import UIKit
import XCTest
@testable import TranslationVerseFeature

@MainActor
final class TranslationVerseSafeAreaTests: XCTestCase {
    /// The verse's rows were inset by the safe area twice.
    func test_rows_areInsetByTheSafeAreaOnce() async throws {
        let databasesURL = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: databasesURL, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: databasesURL) }
        let viewModel = TranslationVerseViewModel(
            startingVerse: try XCTUnwrap(Quran.hafsMadani1405.suras[1].verses.last),
            localTranslationsRetriever: LocalTranslationsRetriever(databasesURL: databasesURL),
            dataService: QuranTextDataService(
                databasesURL: databasesURL,
                quranFileURL: QuranResources.quranUthmaniV2Database
            ),
            actions: TranslationVerseActions(updateCurrentVerseTo: { _ in })
        )
        let window = SafeAreaWindow(frame: CGRect(x: 0, y: 0, width: 844, height: 390))
        defer { window.isHidden = true }
        window.rootViewController = UIHostingController(rootView: TranslationVerseView(viewModel: viewModel))
        window.makeKeyAndVisible()

        // The verse number starts the rows' leading edge, and the Arabic text reaches their trailing edge.
        let rows = try await settledContentExtent(in: window)
        XCTAssertEqual(rows.lowerBound, 59 + ContentDimension.interSpacing, accuracy: 3)
        XCTAssertEqual(rows.upperBound, 844 - 84 - ContentDimension.interSpacing, accuracy: 3)
    }

    // MARK: Private

    /// The horizontal extent of what's drawn over the background, once the verse has loaded and stopped moving.
    private func settledContentExtent(in window: UIWindow) async throws -> ClosedRange<CGFloat> {
        var previous: ClosedRange<CGFloat>?
        for _ in 0 ..< 50 {
            try await Task.sleep(nanoseconds: 100_000_000)
            let extent = try contentExtent(in: window)
            if let extent, extent == previous {
                return extent
            }
            previous = extent
        }
        return try XCTUnwrap(previous, "The verse didn't load")
    }

    /// Reads the drawn pixels, because tests can't see the accessibility elements inside a list.
    private func contentExtent(in window: UIWindow) throws -> ClosedRange<CGFloat>? {
        let width = Int(window.bounds.width)
        let height = Int(window.bounds.height)
        var pixels = [UInt8](repeating: 0, count: width * height)
        try pixels.withUnsafeMutableBytes { bytes in
            let context = try XCTUnwrap(CGContext(
                data: bytes.baseAddress,
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: width,
                space: CGColorSpaceCreateDeviceGray(),
                bitmapInfo: CGImageAlphaInfo.none.rawValue
            ))
            window.layer.render(in: context)
        }
        let background = Int(pixels[0])
        let columns = (0 ..< width).filter { x in
            (0 ..< height).contains { y in abs(Int(pixels[y * width + x]) - background) > 3 }
        }
        guard let first = columns.first, let last = columns.last else {
            return nil
        }
        return CGFloat(first) ... CGFloat(last + 1)
    }
}

/// A window with a side safe area, which a test's window doesn't have.
private final class SafeAreaWindow: UIWindow {
    override var safeAreaInsets: UIEdgeInsets {
        UIEdgeInsets(top: 0, left: 59, bottom: 21, right: 84)
    }
}
