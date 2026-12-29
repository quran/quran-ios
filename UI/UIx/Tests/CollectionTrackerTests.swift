import SwiftUI
import UIKit
import XCTest
@testable import UIx

@MainActor
final class CollectionTrackerTests: XCTestCase {
    /// On iOS 17, links in a row's text don't open while its tracking view is hit-testable. XCTest can't
    /// tap a link, so check that touches beside the text reach what is behind the row.
    func test_trackingViewDoesNotReceiveTouches() throws {
        let tracker = CollectionTracker<String>()
        let window = host(Rows(tracker: tracker))
        defer { window.isHidden = true }
        let backdrop = try XCTUnwrap(window.findSubview(ofType: BackdropView.self))

        for item in Rows.items {
            let frame = try frame(of: item, in: tracker)
            let besideText = CGPoint(x: frame.minX + 5, y: frame.minY + 5)
            XCTAssertIdentical(window.hitTest(besideText, with: nil), backdrop, item)
        }
    }

    func test_itemAtPointReturnsTheItemOfTheRowAtThatPoint() throws {
        let tracker = CollectionTracker<String>()
        let window = host(Rows(tracker: tracker))
        defer { window.isHidden = true }

        for item in Rows.items {
            let frame = try frame(of: item, in: tracker)
            XCTAssertEqual(frame.width, Rows.rowSize.width, accuracy: 0.01)
            XCTAssertEqual(frame.height, Rows.rowSize.height, accuracy: 0.01)
            XCTAssertEqual(tracker.itemAtPoint(CGPoint(x: frame.midX, y: frame.midY)), item)
            XCTAssertNil(tracker.itemAtPoint(CGPoint(x: frame.minX - 5, y: frame.midY)))
        }
    }

    // MARK: Private

    private final class BackdropView: UIView {}

    private struct Backdrop: UIViewRepresentable {
        func makeUIView(context: Context) -> BackdropView {
            BackdropView()
        }

        func updateUIView(_ view: BackdropView, context: Context) {}
    }

    private struct Rows: View {
        static let items = ["first", "second"]
        static let rowSize = CGSize(width: 200, height: 100)

        let tracker: CollectionTracker<String>

        var body: some View {
            VStack(spacing: 0) {
                ForEach(Self.items, id: \.self) { item in
                    Text("[\(item)](https://quran.com)")
                        .frame(width: Self.rowSize.width, height: Self.rowSize.height)
                        .trackingTarget(item: item)
                }
            }
            .background(Backdrop())
            .trackCollection(with: tracker)
        }
    }

    /// The frame of the item's only row, in window coordinates.
    private func frame(of item: String, in tracker: CollectionTracker<String>) throws -> CGRect {
        let frames = tracker.frames { $0 == item }
        XCTAssertEqual(frames.count, 1)
        return try XCTUnwrap(frames.first)
    }

    private func host(_ view: some View) -> UIWindow {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 400, height: 600))
        window.rootViewController = UIHostingController(rootView: view)
        window.makeKeyAndVisible()
        window.layoutIfNeeded()
        return window
    }
}
