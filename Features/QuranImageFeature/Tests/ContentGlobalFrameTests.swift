import AnnotationsService
import ImageService
import QuranGeometry
import QuranKit
import ReadingService
import TestResources
import UIKit
import XCTest
@testable import QuranImageFeature

@MainActor
final class ContentGlobalFrameTests: XCTestCase {
    func test_imagePage_surroundsTheAyahsWordsAcrossLines() {
        let page = Reading.hafs_1405.quran.pages[0]
        let model = ContentImageViewModel(
            reading: .hafs_1405,
            page: page,
            imageDataService: ImageDataService(
                ayahInfoDatabase: TestResources.resourceURL("hafs_1405_ayahinfo.db"),
                imagesURL: TestResources.testDataURL.appendingPathComponent("images"),
                ayahMarkerURL: nil
            ),
            overlayService: VerseOverlayService()
        )
        let ayah = page.verses[1]
        XCTAssertTrue(model.globalFrame(of: [ayah]).isNull, "Before the page loads")

        model.imagePage = ImagePage(
            image: UIImage(),
            wordFrames: WordFrameCollection(frames: [
                wordFrame(ayah, word: 1, line: 1, CGRect(x: 100, y: 50, width: 20, height: 10)),
                wordFrame(ayah, word: 2, line: 2, CGRect(x: 10, y: 60, width: 20, height: 10)),
                wordFrame(page.verses[2], word: 1, line: 3, CGRect(x: 0, y: 70, width: 20, height: 10)),
            ]),
            startAyah: page.firstVerse,
            textColumn: nil
        )
        model.scale = WordFrameScale(scale: 2, xOffset: 0, yOffset: 5)
        model.imageFrame = CGRect(x: 30, y: 100, width: 400, height: 600)

        XCTAssertEqual(model.globalFrame(of: [ayah]), CGRect(x: 50, y: 205, width: 220, height: 40))
    }

    func test_linePage_surroundsTheAyahWhereItsPressed() async throws {
        let reading = Reading.hafs_1441
        let metrics = try XCTUnwrap(reading.linePageMetrics)
        let root = try makeLinePageFiles(metrics: metrics)
        defer { try? FileManager.default.removeItem(at: root) }
        let page = reading.quran.pages[0]
        let model = ContentLineViewModel(
            reading: reading,
            page: page,
            linePageAssetService: LinePageAssetService(
                readingDirectory: root,
                metrics: metrics,
                quran: reading.quran,
                ayahMarkerURL: nil
            ),
            overlayService: VerseOverlayService()
        )
        await model.loadLinePage()
        _ = try XCTUnwrap(model.layout(for: CGSize(width: 400, height: 800), showHeaderFooter: false))
        model.updateContentFrame(CGRect(x: 30, y: 100, width: 400, height: 800))
        let ayah = try XCTUnwrap(model.geometryData.highlightSpans.first?.ayah)

        let frame = model.globalFrame(of: [ayah])

        // Lines overlap, so only the middle of a line surely belongs to it.
        XCTAssertEqual(model.verseAtGlobalPoint(CGPoint(x: frame.midX, y: frame.midY)), ayah)
        XCTAssertNotEqual(model.verseAtGlobalPoint(CGPoint(x: frame.midX, y: frame.midY - 2 * frame.height)), ayah)
        XCTAssertNotEqual(model.verseAtGlobalPoint(CGPoint(x: frame.midX, y: frame.midY + 2 * frame.height)), ayah)
        XCTAssertTrue(model.globalFrame(of: [reading.quran.pages[1].firstVerse]).isNull)
    }

    // MARK: Private

    private func wordFrame(_ ayah: AyahNumber, word: Int, line: Int, _ rect: CGRect) -> WordFrame {
        WordFrame(
            line: line,
            word: Word(verse: ayah, wordNumber: word),
            minX: Int(rect.minX),
            maxX: Int(rect.maxX),
            minY: Int(rect.minY),
            maxY: Int(rect.maxY)
        )
    }
}
