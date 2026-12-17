import QuranAnnotations
import QuranKit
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

    /// The menu asks for its fixed width, not its content's, but no more than the popover offers.
    func test_menu_asksForItsFixedWidthUpToTheOfferedWidth() {
        guard #available(iOS 17.0, *) else { return }

        XCTAssertEqual(preferredWidth(at: .large), popoverWidth, accuracy: 0.5)
        XCTAssertEqual(preferredWidth(at: .large, offeredWidth: 1000), popoverWidth, accuracy: 0.5)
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
        let size = menuRowSize(at: .xSmall, width: .greatestFiniteMagnitude, padded: false, ideal: true)

        XCTAssertEqual(size.width, 6 * 44, accuracy: 0.5)
        XCTAssertEqual(size.height, 44, accuracy: 0.5)
    }

    func test_menuRowColors_spreadAcrossTheRowWhileTheyFitOnOneLine() {
        guard #available(iOS 17.0, *) else { return }
        let rowWidth = 296.0

        let size = menuRowSize(at: .large, width: rowWidth, padded: false)

        XCTAssertEqual(size.width, rowWidth, accuracy: 0.5)
        XCTAssertEqual(size.height, 44, accuracy: 0.5)
    }

    func test_menuRowItemsWithoutWrapping_splitIntoRowsInOrder() {
        let items = HighlightColor.sortedColors.map(NoteCircles.Item.color) + [.remove]

        let rows = NoteCircles.rows(of: items, perRow: 4)

        XCTAssertEqual(rows, [Array(items[0 ..< 4]), Array(items[4...])])
        XCTAssertEqual(NoteCircles.rows(of: items, perRow: 0).count, items.count)
    }

    #if QURAN_SYNC
    /// At accessibility sizes, a location like "at Al-Baqarah 2:255" was wider than the button's text, so the button
    /// widened the menu past the popover.
    func test_readingBookmarkButton_fitsThePopoverWidthAtAccessibilityTextSizes() {
        guard #available(iOS 17.0, *) else { return }
        let ayah = Quran.hafsMadani1405.suras[1].verses[254]
        let rows = [readingBookmarkRow] + ["Khatmah", nil].map { name in
            AyahMenuUI.ReadingBookmarkRow(
                slot: .orange, title: "Move here", name: name, location: .elsewhere(.ayah(ayah)), showsNewBadge: true
            )
        }
        for row in rows {
            for size in [DynamicTypeSize.accessibility1, .accessibility3, .accessibility5] {
                let width = readingBookmarkButtonSize(row, at: size).width
                XCTAssertLessThanOrEqual(width, popoverWidth, "\(row.name ?? "unnamed") at \(size)")
            }
        }
    }
    #endif

    // MARK: Tiles

    func test_tiles_areTheMenusActionsWithoutCopy() {
        XCTAssertEqual(dataObject().tiles.map(\.image), [.play, .repeatRange, .translation, .share])
    }

    /// The translation view already shows the translation.
    func test_tiles_leaveOutTranslationInTheTranslationView() {
        XCTAssertEqual(dataObject(isTranslationView: true).tiles.map(\.image), [.play, .repeatRange, .share])
    }

    func test_tiles_shareWithoutAnEllipsis() {
        XCTAssertEqual(dataObject().tiles.last?.title, "Share")
    }

    /// The sum of these tiles fits, but four tiles as wide as the widest don't, since every tile in a row gets the
    /// same width.
    func test_tileArrangement_widestTileDecidesNotTheSum() {
        let tileWidths: [CGFloat] = [20, 20, 20, 100]

        XCTAssertLessThan(tileWidths.reduce(0, +) + 3 * 6, tilesWidth)
        XCTAssertEqual(AyahMenuTileArrangement.idealWidth(tileWidths: tileWidths, columns: 4, spacing: 6), 4 * 100 + 3 * 6)
        XCTAssertEqual(AyahMenuTileArrangement.idealWidth(tileWidths: tileWidths, columns: 2, spacing: 6), 2 * 100 + 6)
    }

    func test_tiles_englishLabelsFitOneRowAtTheDefaultTextSize() {
        guard #available(iOS 17.0, *) else { return }
        let oneRow = tilesSize(["A"], at: .large)

        XCTAssertEqual(tilesSize(englishTileTitles, at: .large).height, oneRow.height, accuracy: 0.5)
        XCTAssertEqual(tilesSize(Array(englishTileTitles.dropLast()), at: .large).height, oneRow.height, accuracy: 0.5)
    }

    /// Regression: "Translation" had 2 pt on each side of its one-row tile.
    func test_tiles_leaveRoomBesideAOneRowLabel() {
        guard #available(iOS 17.0, *) else { return }
        let label = hostedSize(Text("Translation").font(.caption2).fixedSize(), width: .greatestFiniteMagnitude)
        let tile = hostedSize(
            AyahMenuTiles(tiles: [AyahMenuTile(title: "Translation", image: .translation, action: {})]).fixedSize(),
            width: .greatestFiniteMagnitude
        )

        XCTAssertGreaterThanOrEqual(tile.width - label.width, 2 * 5.5)
    }

    /// A label too wide for a quarter of the width moves the tiles two by two; too wide for half of it on one line,
    /// one per row, so no word breaks.
    func test_tiles_aWiderLabelMovesThemTwoByTwoThenToOneColumn() {
        guard #available(iOS 17.0, *) else { return }
        let wide = "A label wider than half the tiles"
        let oneRow = tilesSize(["A"], at: .large)
        let twoByTwo = tilesSize(["A", "B", "C", twoByTwoTitle], at: .large)
        let oneColumn = tilesSize(["A", "B", "C", wide], at: .large)
        let oneColumnOfThree = tilesSize(["B", "C", wide], at: .large)

        XCTAssertGreaterThan(twoByTwo.height, oneRow.height * 1.3, "Two rows")
        XCTAssertLessThan(twoByTwo.height, oneColumn.height * 0.75, "Not four")
        XCTAssertGreaterThan(oneColumn.height, oneColumnOfThree.height + 20, "A fourth tile adds a row")
        XCTAssertLessThanOrEqual(twoByTwo.width, tilesWidth)
        XCTAssertLessThanOrEqual(oneColumn.width, tilesWidth)
    }

    /// Two by two, a lone last tile takes the whole row rather than half of it.
    func test_tileGrid_loneLastTileSpansTheFullWidth() {
        guard #available(iOS 17.0, *) else { return }
        let line = hostedSize(Text("A"), width: tilesWidth).height
        let grid = hostedSize(
            AyahMenuTileGridLayout(columns: 2, spacing: 6) {
                Text("A")
                Text("B")
                // Wider than half the width, narrower than all of it.
                Text("A label wider than half the width")
                    .fixedSize(horizontal: false, vertical: true)
            },
            width: tilesWidth
        )

        XCTAssertEqual(grid.height, 2 * line + 6, accuracy: 0.5)
    }

    /// At accessibility sizes, "Translation" no longer fits half the width beside its icon, so each tile takes a row.
    func test_tiles_goOneTilePerRowForEnglishAtAccessibilityTextSizes() {
        guard #available(iOS 17.0, *) else { return }
        let singleTile = tilesSize(["A"], at: .accessibility3)
        let shortLabels = tilesSize(["A", "B", "C", "D"], at: .accessibility3)
        let english = tilesSize(englishTileTitles, at: .accessibility3)
        let englishWithoutShare = tilesSize(Array(englishTileTitles.dropLast()), at: .accessibility3)

        XCTAssertEqual(shortLabels.height, singleTile.height, accuracy: 0.5, "Short labels still fit one row")
        XCTAssertGreaterThan(english.height, englishWithoutShare.height + 20, "Share adds a row")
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
    private let englishTileTitles = ["Play", "Repeat", "Translation", "Share"]
    /// Wider than a quarter of the tiles in one row's caption, but fits half of them beside its icon.
    private let twoByTwoTitle = "Translations"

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
            rootView: AyahMenuView(dataObject: dataObject())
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
    private func menuRowSize(at size: DynamicTypeSize, width: CGFloat, padded: Bool = true, ideal: Bool = false) -> CGSize {
        UIHostingController(
            rootView: NoteCircles(selectedColor: .green, style: .menuRow, tapped: { _ in }, remove: {})
                .fixedSize(horizontal: ideal, vertical: false)
                .padding(.horizontal, padded ? 12 : 0)
                .environment(\.locale, Locale(identifier: "en-CA"))
                .typesettingLanguage(Locale.Language(identifier: "en"))
                .dynamicTypeSize(size)
        )
        .sizeThatFits(in: CGSize(width: width, height: .greatestFiniteMagnitude))
    }

    @available(iOS 17.0, *)
    private func tilesSize(_ titles: [String], at size: DynamicTypeSize) -> CGSize {
        let images: [NoorSystemImage] = [.play, .repeatRange, .translation, .share]
        precondition(titles.count <= images.count)
        let tiles = zip(titles, images).map { AyahMenuTile(title: $0, image: $1, action: {}) }
        return hostedSize(AyahMenuTiles(tiles: tiles), at: size, width: tilesWidth)
    }

    @available(iOS 17.0, *)
    private func hostedSize(_ view: some View, at size: DynamicTypeSize = .large, width: CGFloat) -> CGSize {
        UIHostingController(
            rootView: view
                .environment(\.locale, Locale(identifier: "en-CA"))
                .typesettingLanguage(Locale.Language(identifier: "en"))
                .dynamicTypeSize(size)
        )
        .sizeThatFits(in: CGSize(width: width, height: .greatestFiniteMagnitude))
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
    private func readingBookmarkButtonSize(_ row: AyahMenuUI.ReadingBookmarkRow, at size: DynamicTypeSize) -> CGSize {
        hostedSize(
            AyahMenuReadingBookmarkButton(state: .available(row), toggle: {}, showAll: {}).padding(.horizontal, 12),
            at: size,
            width: popoverWidth
        )
    }
    #endif

    private func dataObject(isTranslationView: Bool = false) -> AyahMenuUI.DataObject {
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
            isTranslationView: isTranslationView,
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
            isTranslationView: isTranslationView
        )
        #endif
    }
}
