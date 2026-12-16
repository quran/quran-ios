import QuranAnnotations
import SwiftUI
import UIKit
import UIx
import XCTest
@testable import NoorUI

@MainActor
final class AyahMenuViewLayoutTests: XCTestCase {
    /// At Accessibility XL the menu asked its popover for about 517 points, wider than the screen,
    /// so UIKit narrowed the popover and the menu ran off both edges.
    func test_menu_asksForNoMoreThanThePopoverWidthAtLargerTextSizes() {
        guard #available(iOS 17.0, *) else { return }
        for size in [UIContentSizeCategory.extraExtraExtraLarge, .accessibilityExtraLarge, .accessibilityExtraExtraExtraLarge] {
            XCTAssertLessThanOrEqual(preferredWidth(at: size), popoverWidth + 0.5, "at \(size.rawValue)")
        }
    }

    /// The menu asks for its fixed width, not its content's, however much more the popover offers.
    func test_menu_asksForItsFixedWidthAtTheDefaultTextSize() {
        guard #available(iOS 17.0, *) else { return }

        XCTAssertEqual(preferredWidth(at: .large), popoverWidth, accuracy: 0.5)
        XCTAssertEqual(preferredWidth(at: .large, offeredWidth: 1000), popoverWidth, accuracy: 0.5)
    }

    /// On a screen narrower than the menu, the menu keeps to the width the popover offers.
    func test_menu_keepsToANarrowerPopover() {
        guard #available(iOS 17.0, *) else { return }

        XCTAssertLessThanOrEqual(preferredWidth(at: .large, offeredWidth: 300), 300.5)
    }

    /// The popover then gives the menu the width it asked for, rounded to pixels, so a fraction of a point short.
    /// No row may move its subtitle under its title there, which would make the menu taller.
    func test_menu_keepsItsOneLineRowsAtTheWidthItAskedFor() {
        guard #available(iOS 17.0, *) else { return }
        let pixelRounded = preferredSizes(at: .large)
        let halfPointShort = preferredSizes(at: .large, reoffering: { $0 - 0.5 })

        for (sizes, offer) in [(pixelRounded, "pixel-rounded"), (halfPointShort, "half a point short")] {
            XCTAssertEqual(sizes.reoffered.height, sizes.asked.height, accuracy: 0.5, offer)
        }
    }

    func test_menuRowColors_fitThePopoverWidthAtAccessibilityTextSizes() {
        guard #available(iOS 17.0, *) else { return }
        for size in [DynamicTypeSize.accessibility1, .accessibility3, .accessibility5] {
            XCTAssertLessThanOrEqual(menuRowSize(at: size, width: popoverWidth).width, popoverWidth, "at \(size)")
        }
    }

    func test_menuRowColors_keepFullTapAreasAtSmallTextSizes() {
        guard #available(iOS 17.0, *) else { return }
        let size = menuRowSize(at: .xSmall, width: .greatestFiniteMagnitude, padded: false)

        XCTAssertEqual(size.width, 6 * 44, accuracy: 0.5)
        XCTAssertEqual(size.height, 44, accuracy: 0.5)
    }

    func test_menuRowItemsWithoutWrapping_splitIntoRowsInOrder() {
        let items = HighlightColor.sortedColors.map(NoteCircles.Item.color) + [.remove]

        let rows = NoteCircles.rows(of: items, perRow: 4)

        XCTAssertEqual(rows, [Array(items[0 ..< 4]), Array(items[4...])])
        XCTAssertEqual(NoteCircles.rows(of: items, perRow: 0).count, items.count)
    }

    #if QURAN_SYNC
    /// The button's main part wraps its text, so with its trailing chevron it stays within the popover.
    func test_readingBookmarkButton_fitsThePopoverWidthAtAccessibilityTextSizes() {
        guard #available(iOS 17.0, *) else { return }
        for size in [DynamicTypeSize.accessibility1, .accessibility3, .accessibility5] {
            XCTAssertLessThanOrEqual(readingBookmarkButtonSize(at: size, width: popoverWidth).width, popoverWidth, "at \(size)")
        }
    }
    #endif

    // MARK: Tiles

    func test_tileArrangement_oneRowNeedsTheWidestTileTimesTheCount() {
        let width = AyahMenuTileArrangement.oneRowWidth(tileWidths: [24, 40, 62, 43], spacing: 6)

        XCTAssertEqual(width, 4 * 62 + 3 * 6)
    }

    /// The sum of these tiles fits, but four tiles as wide as the widest don't, so they go two by two.
    func test_tileArrangement_widestTileDecidesNotTheSum() {
        let tileWidths: [CGFloat] = [20, 20, 20, 100]
        let availableWidth: CGFloat = 296

        XCTAssertLessThan(tileWidths.reduce(0, +) + 3 * 6, availableWidth)
        XCTAssertGreaterThan(AyahMenuTileArrangement.oneRowWidth(tileWidths: tileWidths, spacing: 6), availableWidth)
        XCTAssertLessThan(
            AyahMenuTileArrangement.equalTileWidth(availableWidth: availableWidth, count: tileWidths.count, spacing: 6),
            100
        )
    }

    func test_tileArrangement_threeTilesFitWiderTiles() {
        XCTAssertEqual(AyahMenuTileArrangement.equalTileWidth(availableWidth: 296, count: 3, spacing: 6), (296 - 12) / 3)
        XCTAssertLessThanOrEqual(AyahMenuTileArrangement.oneRowWidth(tileWidths: [90, 40, 30], spacing: 6), 296)
        XCTAssertGreaterThan(AyahMenuTileArrangement.oneRowWidth(tileWidths: [90, 40, 30, 20], spacing: 6), 296)
    }

    func test_tiles_englishLabelsFitOneRowAtTheDefaultTextSize() {
        guard #available(iOS 17.0, *) else { return }
        let oneRow = tilesSize(["A", "B", "C", "D"], at: .large)

        XCTAssertEqual(tilesSize(englishTileTitles, at: .large).height, oneRow.height, accuracy: 0.5)
        XCTAssertEqual(tilesSize(Array(englishTileTitles.dropLast()), at: .large).height, oneRow.height, accuracy: 0.5)
    }

    func test_tiles_oneWideLabelMovesThemTwoByTwo() {
        guard #available(iOS 17.0, *) else { return }
        let oneRow = tilesSize(["A", "B", "C", "D"], at: .large)
        let twoByTwo = tilesSize(["A", "B", "C", "A label wider than a quarter"], at: .large)

        XCTAssertGreaterThan(twoByTwo.height, oneRow.height * 1.3)
        XCTAssertLessThanOrEqual(twoByTwo.width, tilesWidth)
    }

    func test_tiles_goTwoByTwoAtAccessibilityTextSizes() {
        guard #available(iOS 17.0, *) else { return }
        let oneRow = tilesSize(["A", "B", "C", "D"], at: .accessibility3)
        let english = tilesSize(englishTileTitles, at: .accessibility3)

        XCTAssertGreaterThan(english.height, oneRow.height * 1.3)
        XCTAssertLessThanOrEqual(english.width, tilesWidth)
    }

    #if !QURAN_SYNC
    /// At Accessibility XL the five highlight colors needed about 446 points in one row, wider than the screen.
    func test_highlightColors_fitThePopoverWidthAtLargerTextSizes() {
        guard #available(iOS 17.0, *) else { return }
        for size in [DynamicTypeSize.xxxLarge, .accessibility3, .accessibility5] {
            XCTAssertLessThanOrEqual(highlightColorsSize(at: size, width: popoverWidth).width, popoverWidth, "at \(size)")
        }
    }

    /// The colors replace a menu that can be narrower than them, so at the default text size they keep one row
    /// and the popover widens to fit them.
    func test_highlightColors_stayOnOneRowAtTheDefaultTextSize() {
        guard #available(iOS 17.0, *) else { return }
        let oneRow = highlightColorsSize(at: .large, width: .greatestFiniteMagnitude)
        let inNarrowerMenu = highlightColorsSize(at: .large, width: oneRow.width - 40)

        XCTAssertEqual(inNarrowerMenu.width, oneRow.width, accuracy: 0.5)
        XCTAssertEqual(inNarrowerMenu.height, oneRow.height, accuracy: 0.5)
    }
    #endif

    // MARK: Private

    private let popoverWidth = 320.0
    /// The menu's width less the tiles' 12-point insets.
    private let tilesWidth = 296.0
    private let englishTileTitles = ["Play", "Repeat", "Translation", "Share..."]

    @available(iOS 17.0, *)
    private func preferredWidth(at size: UIContentSizeCategory, offeredWidth: CGFloat? = nil) -> CGFloat {
        preferredSizes(at: size, offeredWidth: offeredWidth).asked.width
    }

    /// Hosts the menu like the ayah menu popover does and returns the size it asks the popover for. Then, like the
    /// popover, gives the menu a width derived from that one, rounded down to pixels by default, and returns the
    /// size it asks for there.
    ///
    /// The row titles come from the test process's localization, so these sizes assume it runs in English, like
    /// the other layout tests.
    @available(iOS 17.0, *)
    private func preferredSizes(
        at size: UIContentSizeCategory,
        offeredWidth: CGFloat? = nil,
        reoffering reofferedWidth: ((CGFloat) -> CGFloat)? = nil
    ) -> (asked: CGSize, reoffered: CGSize) {
        let container = UIViewController()
        container.traitOverrides.preferredContentSizeCategory = size
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 402, height: 874))
        window.rootViewController = container
        window.makeKeyAndVisible()
        defer { window.isHidden = true }

        let menu = AutoUpdatingPreferredContentSizeHostingController(
            rootView: AyahMenuView(dataObject: dataObject)
                .environment(\.locale, Locale(identifier: "en-CA"))
                .typesettingLanguage(Locale.Language(identifier: "en"))
        )
        container.addChild(menu)
        menu.view.frame = CGRect(x: 0, y: 0, width: offeredWidth ?? popoverWidth, height: 600)
        container.view.addSubview(menu.view)
        menu.didMove(toParent: container)
        // The menu reports its size a run loop after layout.
        let deadline = Date(timeIntervalSinceNow: 2)
        while menu.preferredContentSize == .zero, Date() < deadline {
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.05))
        }
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.3))
        let asked = menu.preferredContentSize

        let scale = window.screen.scale
        menu.view.frame.size.width = reofferedWidth?(asked.width) ?? (asked.width * scale).rounded(.down) / scale
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.3))

        return (asked, menu.preferredContentSize)
    }

    #if !QURAN_SYNC
    @available(iOS 17.0, *)
    private func highlightColorsSize(at size: DynamicTypeSize, width: CGFloat) -> CGSize {
        UIHostingController(
            rootView: NoteCircles(selectedColor: .green, tapped: { _ in })
                .padding()
                .environment(\.locale, Locale(identifier: "en-CA"))
                .typesettingLanguage(Locale.Language(identifier: "en"))
                .dynamicTypeSize(size)
        )
        .sizeThatFits(in: CGSize(width: width, height: .greatestFiniteMagnitude))
    }
    #endif

    @available(iOS 17.0, *)
    private func menuRowSize(at size: DynamicTypeSize, width: CGFloat, padded: Bool = true) -> CGSize {
        UIHostingController(
            rootView: NoteCircles(selectedColor: .green, style: .menuRow, tapped: { _ in }, remove: {})
                .padding(.horizontal, padded ? nil : 0)
                .environment(\.locale, Locale(identifier: "en-CA"))
                .typesettingLanguage(Locale.Language(identifier: "en"))
                .dynamicTypeSize(size)
        )
        .sizeThatFits(in: CGSize(width: width, height: .greatestFiniteMagnitude))
    }

    @available(iOS 17.0, *)
    private func tilesSize(_ titles: [String], at size: DynamicTypeSize) -> CGSize {
        let tiles = titles.map { AyahMenuTile(title: $0, image: .play, action: {}) }
        return UIHostingController(
            rootView: AyahMenuTiles(tiles: tiles)
                .environment(\.locale, Locale(identifier: "en-CA"))
                .typesettingLanguage(Locale.Language(identifier: "en"))
                .dynamicTypeSize(size)
        )
        .sizeThatFits(in: CGSize(width: tilesWidth, height: .greatestFiniteMagnitude))
    }

    #if QURAN_SYNC
    private let readingBookmarkRow = AyahMenuUI.ReadingBookmarkRow(
        slot: .teal,
        title: "Set here",
        name: "A long reading bookmark name",
        location: .unplaced,
        showsNewBadge: true
    )

    @available(iOS 17.0, *)
    private func readingBookmarkButtonSize(at size: DynamicTypeSize, width: CGFloat) -> CGSize {
        UIHostingController(
            rootView: AyahMenuReadingBookmarkButton(state: .available(readingBookmarkRow), toggle: {}, showAll: {})
                .padding(.horizontal, 12)
                .environment(\.locale, Locale(identifier: "en-CA"))
                .typesettingLanguage(Locale.Language(identifier: "en"))
                .dynamicTypeSize(size)
        )
        .sizeThatFits(in: CGSize(width: width, height: .greatestFiniteMagnitude))
    }
    #endif

    private var dataObject: AyahMenuUI.DataObject {
        #if QURAN_SYNC
        let actions = AyahMenuUI.Actions(
            play: {},
            repeatVerses: {},
            highlight: { _ in },
            removeHighlight: {},
            bookmark: {},
            addNote: {},
            deleteNote: {},
            showTranslation: {},
            share: {},
            toggleReadingBookmark: {},
            showReadingBookmarkMenu: {}
        )
        return AyahMenuUI.DataObject(
            state: .noHighlight,
            notesTitle: "Notes",
            isInCollection: false,
            selectedHighlightColor: .green,
            isHighlighted: true,
            playSubtitle: "to the end of Juz'",
            repeatSubtitle: "selected verse",
            actions: actions,
            isTranslationView: false,
            readingBookmarkState: .available(readingBookmarkRow)
        )
        #else
        let actions = AyahMenuUI.Actions(
            play: {},
            repeatVerses: {},
            highlight: { _ in },
            addNote: {},
            deleteNote: {},
            showTranslation: {},
            share: {}
        )
        return AyahMenuUI.DataObject(
            highlightingColor: .green,
            state: .highlighted,
            playSubtitle: "to the end of Juz'",
            repeatSubtitle: "selected verse",
            actions: actions,
            isTranslationView: false
        )
        #endif
    }
}
