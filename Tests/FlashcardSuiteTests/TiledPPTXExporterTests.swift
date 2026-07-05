import AppKit
import Foundation
import XCTest
import ZIPFoundation
@testable import FlashcardSuiteCore

final class TiledPPTXExporterTests: XCTestCase {
    // MARK: - computeGrid

    func testComputeGridNearSquareTable() {
        let expectations: [(tiles: Int, rows: Int, cols: Int)] = [
            (1, 1, 1),
            (2, 1, 2),
            (4, 2, 2),
            (5, 2, 3),
            (6, 2, 3),
            (9, 3, 3),
            (30, 5, 6)
        ]

        for expectation in expectations {
            let grid = TiledPPTXExporter.computeGrid(tiles: expectation.tiles)
            XCTAssertEqual(grid.rows, expectation.rows, "rows for \(expectation.tiles) tiles")
            XCTAssertEqual(grid.cols, expectation.cols, "cols for \(expectation.tiles) tiles")
        }
    }

    // MARK: - makeTiledPPTX structure

    func testMakesOneSlidePerImageWithTilesPerSlideCopiesEach() throws {
        let imageA = try makeTestPNG(width: 4, height: 4) { _, _ in .systemBlue }
        let imageB = try makeTestPNG(width: 6, height: 3) { _, _ in .systemRed }

        let data = try TiledPPTXExporter.makeTiledPPTX(
            images: [imageA, imageB],
            tilesPerSlide: 4,
            orientation: .landscape
        )
        let archive = try Archive(data: data, accessMode: .read)

        XCTAssertNotNil(archive["ppt/slides/slide1.xml"])
        XCTAssertNotNil(archive["ppt/slides/slide2.xml"])
        XCTAssertNil(archive["ppt/slides/slide3.xml"])

        let slide1XML = try String(decoding: archive.data(for: "ppt/slides/slide1.xml"), as: UTF8.self)
        let slide2XML = try String(decoding: archive.data(for: "ppt/slides/slide2.xml"), as: UTF8.self)
        XCTAssertEqual(slide1XML.occurrenceCount(of: "<p:pic"), 4)
        XCTAssertEqual(slide2XML.occurrenceCount(of: "<p:pic"), 4)

        XCTAssertNotNil(archive["ppt/media/image1.png"])
        XCTAssertNotNil(archive["ppt/media/image2.png"])
        XCTAssertNil(archive["ppt/media/image3.png"])

        let contentTypesXML = try String(decoding: archive.data(for: "[Content_Types].xml"), as: UTF8.self)
        XCTAssertTrue(contentTypesXML.contains("/ppt/slides/slide1.xml"))
        XCTAssertTrue(contentTypesXML.contains("/ppt/slides/slide2.xml"))
        XCTAssertTrue(contentTypesXML.contains("Extension=\"png\""))
    }

    // MARK: - Orientation / slide size

    func testPortraitSlideDimensionsMatchPowerPointExporterConstants() throws {
        let image = try makeTestPNG(width: 2, height: 2) { _, _ in .systemBlue }
        let data = try TiledPPTXExporter.makeTiledPPTX(images: [image], tilesPerSlide: 1, orientation: .portrait)
        let archive = try Archive(data: data, accessMode: .read)

        let presentationXML = try String(decoding: archive.data(for: "ppt/presentation.xml"), as: UTF8.self)
        XCTAssertTrue(presentationXML.contains("cx=\"7772400\""))
        XCTAssertTrue(presentationXML.contains("cy=\"10058400\""))
        XCTAssertTrue(presentationXML.contains("type=\"letter\""))
    }

    func testLandscapeSlideDimensionsMatchPowerPointExporterConstants() throws {
        let image = try makeTestPNG(width: 2, height: 2) { _, _ in .systemGreen }
        let data = try TiledPPTXExporter.makeTiledPPTX(images: [image], tilesPerSlide: 1, orientation: .landscape)
        let archive = try Archive(data: data, accessMode: .read)

        let presentationXML = try String(decoding: archive.data(for: "ppt/presentation.xml"), as: UTF8.self)
        XCTAssertTrue(presentationXML.contains("cx=\"10058400\""))
        XCTAssertTrue(presentationXML.contains("cy=\"7772400\""))
        XCTAssertTrue(presentationXML.contains("type=\"letter\""))
    }

    // MARK: - Clamping

    func testTilesPerSlideZeroBehavesAsOne() throws {
        let image = try makeTestPNG(width: 2, height: 2) { _, _ in .systemBlue }
        let data = try TiledPPTXExporter.makeTiledPPTX(images: [image], tilesPerSlide: 0, orientation: .portrait)
        let archive = try Archive(data: data, accessMode: .read)
        let slideXML = try String(decoding: archive.data(for: "ppt/slides/slide1.xml"), as: UTF8.self)
        XCTAssertEqual(slideXML.occurrenceCount(of: "<p:pic"), 1)
    }

    func testTilesPerSlideNinetyNineBehavesAsThirty() throws {
        let image = try makeTestPNG(width: 2, height: 2) { _, _ in .systemBlue }
        let data = try TiledPPTXExporter.makeTiledPPTX(images: [image], tilesPerSlide: 99, orientation: .portrait)
        let archive = try Archive(data: data, accessMode: .read)
        let slideXML = try String(decoding: archive.data(for: "ppt/slides/slide1.xml"), as: UTF8.self)
        XCTAssertEqual(slideXML.occurrenceCount(of: "<p:pic"), 30)
    }

    // MARK: - Image normalization

    func testNonPNGJPEGInputIsNormalizedToPNG() throws {
        // TIFF representation, which is neither PNG nor JPEG.
        let image = NSImage(size: NSSize(width: 4, height: 4))
        image.lockFocus()
        NSColor.systemBlue.setFill()
        NSRect(x: 0, y: 0, width: 4, height: 4).fill()
        image.unlockFocus()
        guard let tiffData = image.tiffRepresentation else {
            return XCTFail("Failed to build TIFF test fixture")
        }

        let data = try TiledPPTXExporter.makeTiledPPTX(images: [tiffData], tilesPerSlide: 1, orientation: .portrait)
        let archive = try Archive(data: data, accessMode: .read)
        XCTAssertNotNil(archive["ppt/media/image1.png"])
    }

    // MARK: - Errors

    func testEmptyImagesThrows() {
        XCTAssertThrowsError(
            try TiledPPTXExporter.makeTiledPPTX(images: [], tilesPerSlide: 4, orientation: .portrait)
        )
    }

    // MARK: - countingGrid

    func testCountingGridPresetTable() {
        let expectations: [(copies: Int, rows: Int, cols: Int)] = [
            (1, 1, 1),
            (2, 1, 2),
            (3, 1, 3),
            (4, 2, 2),
            (5, 2, 3),
            (6, 2, 3),
            (7, 3, 3),
            (9, 3, 3),
            (10, 3, 4),
            (12, 3, 4),
            (13, 4, 4),
            (16, 4, 4),
            (20, 4, 5)
        ]

        for expectation in expectations {
            let grid = TiledPPTXExporter.countingGrid(copies: expectation.copies)
            XCTAssertEqual(grid.rows, expectation.rows, "rows for \(expectation.copies) copies")
            XCTAssertEqual(grid.cols, expectation.cols, "cols for \(expectation.copies) copies")
        }
    }

    // MARK: - makeCountingPPTX structure

    func testMakesOneSlidePerCountingSlideWithItsOwnCopyCount() throws {
        let imageA = try makeTestPNG(width: 4, height: 4) { _, _ in .systemBlue }
        let imageB = try makeTestPNG(width: 6, height: 3) { _, _ in .systemRed }

        let data = try TiledPPTXExporter.makeCountingPPTX(
            slides: [
                CountingSlide(imageData: imageA, copies: 3),
                CountingSlide(imageData: imageB, copies: 5)
            ],
            orientation: .landscape
        )
        let archive = try Archive(data: data, accessMode: .read)

        XCTAssertNotNil(archive["ppt/slides/slide1.xml"])
        XCTAssertNotNil(archive["ppt/slides/slide2.xml"])
        XCTAssertNil(archive["ppt/slides/slide3.xml"])

        let slide1XML = try String(decoding: archive.data(for: "ppt/slides/slide1.xml"), as: UTF8.self)
        let slide2XML = try String(decoding: archive.data(for: "ppt/slides/slide2.xml"), as: UTF8.self)
        XCTAssertEqual(slide1XML.occurrenceCount(of: "<p:pic"), 3)
        XCTAssertEqual(slide2XML.occurrenceCount(of: "<p:pic"), 5)

        XCTAssertNotNil(archive["ppt/media/image1.png"])
        XCTAssertNotNil(archive["ppt/media/image2.png"])
        XCTAssertNil(archive["ppt/media/image3.png"])
    }

    // MARK: - Counting orientation / slide size

    func testCountingPortraitSlideDimensionsMatchLetterEMUConstants() throws {
        let image = try makeTestPNG(width: 2, height: 2) { _, _ in .systemBlue }
        let data = try TiledPPTXExporter.makeCountingPPTX(
            slides: [CountingSlide(imageData: image, copies: 1)],
            orientation: .portrait
        )
        let archive = try Archive(data: data, accessMode: .read)

        let presentationXML = try String(decoding: archive.data(for: "ppt/presentation.xml"), as: UTF8.self)
        XCTAssertTrue(presentationXML.contains("cx=\"7772400\""))
        XCTAssertTrue(presentationXML.contains("cy=\"10058400\""))
        XCTAssertTrue(presentationXML.contains("type=\"letter\""))
    }

    func testCountingLandscapeSlideDimensionsMatchLetterEMUConstants() throws {
        let image = try makeTestPNG(width: 2, height: 2) { _, _ in .systemGreen }
        let data = try TiledPPTXExporter.makeCountingPPTX(
            slides: [CountingSlide(imageData: image, copies: 1)],
            orientation: .landscape
        )
        let archive = try Archive(data: data, accessMode: .read)

        let presentationXML = try String(decoding: archive.data(for: "ppt/presentation.xml"), as: UTF8.self)
        XCTAssertTrue(presentationXML.contains("cx=\"10058400\""))
        XCTAssertTrue(presentationXML.contains("cy=\"7772400\""))
        XCTAssertTrue(presentationXML.contains("type=\"letter\""))
    }

    // MARK: - Counting clamping

    func testCountingCopiesZeroBehavesAsOne() throws {
        let image = try makeTestPNG(width: 2, height: 2) { _, _ in .systemBlue }
        let data = try TiledPPTXExporter.makeCountingPPTX(
            slides: [CountingSlide(imageData: image, copies: 0)],
            orientation: .portrait
        )
        let archive = try Archive(data: data, accessMode: .read)
        let slideXML = try String(decoding: archive.data(for: "ppt/slides/slide1.xml"), as: UTF8.self)
        XCTAssertEqual(slideXML.occurrenceCount(of: "<p:pic"), 1)
    }

    func testCountingCopiesNinetyNineClampsToSixteen() throws {
        let image = try makeTestPNG(width: 2, height: 2) { _, _ in .systemBlue }
        let data = try TiledPPTXExporter.makeCountingPPTX(
            slides: [CountingSlide(imageData: image, copies: 99)],
            orientation: .portrait
        )
        let archive = try Archive(data: data, accessMode: .read)
        let slideXML = try String(decoding: archive.data(for: "ppt/slides/slide1.xml"), as: UTF8.self)
        XCTAssertEqual(slideXML.occurrenceCount(of: "<p:pic"), 16)
    }

    func testCountingEmptySlidesThrows() {
        XCTAssertThrowsError(
            try TiledPPTXExporter.makeCountingPPTX(slides: [], orientation: .portrait)
        )
    }
}

private extension Archive {
    func data(for path: String) throws -> Data {
        let entry = try XCTUnwrap(self[path])
        var data = Data()
        _ = try extract(entry) { chunk in
            data.append(chunk)
        }
        return data
    }
}

private extension String {
    func occurrenceCount(of substring: String) -> Int {
        guard !substring.isEmpty else { return 0 }
        var count = 0
        var searchRange = startIndex..<endIndex
        while let range = range(of: substring, range: searchRange) {
            count += 1
            searchRange = range.upperBound..<endIndex
        }
        return count
    }
}
