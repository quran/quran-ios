import SwiftUI
import UIKit
import XCTest
@testable import UIx

/// Lays out a large and a small text twice, one pair a row.
@MainActor
final class WrappingHStackTests: XCTestCase {
    func test_firstTextBaseline_putsEachRowOnOneBaseline() throws {
        guard #available(iOS 16.0, *) else { throw XCTSkip("WrappingHStack needs iOS 16") }
        let layout = try layOut(.firstTextBaseline)

        XCTAssertEqual(layout.items[0].firstBaseline, layout.items[1].firstBaseline, accuracy: 0.01)
        XCTAssertEqual(layout.items[2].firstBaseline, layout.items[3].firstBaseline, accuracy: 0.01)
        XCTAssertEqual(layout.items[2].frame.minY, layout.items[0].frame.maxY, accuracy: 0.01)
        XCTAssertGreaterThan(layout.items[1].frame.minY, layout.items[0].frame.minY)
    }

    func test_reportsFirstRowFirstBaselineAndLastRowLastBaseline() throws {
        guard #available(iOS 16.0, *) else { throw XCTSkip("WrappingHStack needs iOS 16") }
        let layout = try layOut(.firstTextBaseline)

        XCTAssertEqual(layout.stackFirstBaseline, layout.items[0].firstBaseline, accuracy: 0.01)
        XCTAssertEqual(layout.stackLastBaseline, layout.items[3].lastBaseline, accuracy: 0.01)
        XCTAssertGreaterThan(layout.stackLastBaseline, layout.stackFirstBaseline)
    }

    func test_topCenterAndBottom_placeEachRowAroundItsTallestItem() throws {
        guard #available(iOS 16.0, *) else { throw XCTSkip("WrappingHStack needs iOS 16") }
        let cases: [(VerticalAlignment, (CGRect) -> CGFloat)] = [(.top, \.minY), (.center, \.midY), (.bottom, \.maxY)]
        for (alignment, guide) in cases {
            let items = try layOut(alignment).items
            let large = items[0].frame
            let small = items[1].frame

            XCTAssertEqual(guide(small), guide(large), accuracy: 0.01, "\(alignment)")
            XCTAssertEqual(items[2].frame.minY, large.maxY, accuracy: 0.01, "\(alignment)")
            XCTAssertEqual(items[3].frame.minY - items[2].frame.minY, small.minY - large.minY, accuracy: 0.01, "\(alignment)")
        }
    }

    /// A reading bookmark toast drew "Reading bookmark Al-Kahf / removed from / , Page 300": iOS 17 measures
    /// wrapped text at its widest line, which left room for the sura name beside the first line.
    func test_wrappedItem_takesItsOwnRow() throws {
        guard #available(iOS 16.0, *) else { throw XCTSkip("WrappingHStack needs iOS 16") }
        let font = Font.subheadline.weight(.semibold)
        let text = "Reading bookmark removed from "
        // Wide enough for the sura name beside "Reading bookmark", too narrow for " removed" there, so the text
        // wraps after "bookmark" and leaves room on its first line.
        let firstLine = width(Text("Reading bookmark").font(font))
        let sura = width(Text("Al-Kahf").font(font))
        let nextWord = width(Text(" removed").font(font))
        try XCTSkipUnless(sura + 2 < nextWord, "Font metrics leave no width that reproduces the layout")
        let stackWidth = firstLine + (sura + nextWord) / 2

        let recorder = PlacementRecorder()
        let stack = WrappingHStack(
            alignment: Alignment(horizontal: .leading, vertical: .firstTextBaseline),
            horizontalSpacing: 0,
            verticalSpacing: 0,
            fitContentWidth: true
        ) {
            // MultipartText formats start and end with empty parts, which mustn't take rows of their own.
            RecordingLayout(id: ToastPart.leadingEmpty, recorder: recorder) { Text("") }
            RecordingLayout(id: ToastPart.text, recorder: recorder) { Text(text) }
            RecordingLayout(id: ToastPart.sura, recorder: recorder) { Text("Al-Kahf") }
            RecordingLayout(id: ToastPart.page, recorder: recorder) { Text(", Page 300") }
            RecordingLayout(id: ToastPart.trailingEmpty, recorder: recorder) { Text("") }
        }
        .font(font)
        .frame(width: stackWidth)
        .environment(\.layoutDirection, .leftToRight)

        let renderer = ImageRenderer(content: stack)
        _ = renderer.uiImage

        let wrapped = try XCTUnwrap(recorder.items[ToastPart.text])
        let suraName = try XCTUnwrap(recorder.items[ToastPart.sura])
        let page = try XCTUnwrap(recorder.items[ToastPart.page])
        let leadingEmpty = try XCTUnwrap(recorder.items[ToastPart.leadingEmpty])
        let trailingEmpty = try XCTUnwrap(recorder.items[ToastPart.trailingEmpty])
        XCTAssertGreaterThan(wrapped.lastBaseline, wrapped.firstBaseline, "The text should wrap")
        XCTAssertEqual(leadingEmpty.firstBaseline, wrapped.firstBaseline, accuracy: 0.01, "An empty part adds no row")
        XCTAssertEqual(suraName.frame.minX, wrapped.frame.minX, accuracy: 0.01)
        XCTAssertGreaterThanOrEqual(suraName.frame.minY, wrapped.frame.maxY - 0.01)
        XCTAssertEqual(page.firstBaseline, suraName.firstBaseline, accuracy: 0.01)
        XCTAssertEqual(page.frame.minX, suraName.frame.maxX, accuracy: 0.01)
        XCTAssertEqual(trailingEmpty.firstBaseline, suraName.firstBaseline, accuracy: 0.01, "An empty part adds no row")
    }

    // MARK: Private

    private struct Placement {
        var items: [PlacedItem]
        var stackFirstBaseline: CGFloat
        var stackLastBaseline: CGFloat
    }

    @available(iOS 16.0, *)
    private func layOut(_ alignment: VerticalAlignment) throws -> Placement {
        let recorder = PlacementRecorder()
        let texts = [Text("Ag").font(.system(size: 40)), Text("Ag").font(.system(size: 12))]
        let pairWidth = texts.map(width).reduce(0, +)
        let stack = WrappingHStack(
            alignment: Alignment(horizontal: .leading, vertical: alignment),
            horizontalSpacing: 0,
            verticalSpacing: 0
        ) {
            ForEach(0 ..< 4, id: \.self) { index in
                RecordingLayout(id: index, recorder: recorder) {
                    texts[index % 2]
                }
            }
        }
        let content = RecordingLayout(id: -1, recorder: recorder) {
            stack
        }
        .frame(width: pairWidth + 1)
        .environment(\.layoutDirection, .leftToRight)

        let renderer = ImageRenderer(content: content)
        _ = renderer.uiImage

        let items = try (0 ..< 4).map { try XCTUnwrap(recorder.items[$0]) }
        let stackItem = try XCTUnwrap(recorder.items[-1])
        return Placement(items: items, stackFirstBaseline: stackItem.firstBaseline, stackLastBaseline: stackItem.lastBaseline)
    }

    private func width(_ text: Text) -> CGFloat {
        UIHostingController(rootView: text.fixedSize())
            .sizeThatFits(in: CGSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude))
            .width
    }
}

/// Recording ids for the reading bookmark toast's parts.
private enum ToastPart {
    static let leadingEmpty = 10
    static let text = 11
    static let sura = 12
    static let page = 13
    static let trailingEmpty = 14
}

private struct PlacedItem {
    var frame: CGRect
    var firstBaseline: CGFloat
    var lastBaseline: CGFloat
}

private final class PlacementRecorder {
    var items: [Int: PlacedItem] = [:]
}

/// Records where its only subview is placed, and passes the subview's text baselines through.
@available(iOS 16.0, *)
private struct RecordingLayout: Layout {
    let id: Int
    let recorder: PlacementRecorder

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        subviews[0].sizeThatFits(proposal)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let dimensions = subviews[0].dimensions(in: proposal)
        recorder.items[id] = PlacedItem(
            frame: CGRect(origin: bounds.origin, size: CGSize(width: dimensions.width, height: dimensions.height)),
            firstBaseline: bounds.minY + dimensions[.firstTextBaseline],
            lastBaseline: bounds.minY + dimensions[.lastTextBaseline]
        )
        subviews[0].place(at: bounds.origin, proposal: proposal)
    }

    func explicitAlignment(
        of guide: VerticalAlignment,
        in bounds: CGRect,
        proposal: ProposedViewSize,
        subviews: Subviews,
        cache: inout ()
    ) -> CGFloat? {
        subviews[0].dimensions(in: proposal)[explicit: guide].map { bounds.minY + $0 }
    }
}
