import AppKit
import Foundation
import XCTest
@testable import FlashcardSuiteCore

final class PPTXImageExtractorTests: XCTestCase {
    func testExtractsOneImagePerSlideInOrder() throws {
        let image1 = try makeTestPNG(width: 2, height: 2) { _, _ in .systemRed }
        let image2 = try makeTestPNG(width: 3, height: 3) { _, _ in .systemGreen }
        let image3 = try makeTestPNG(width: 4, height: 4) { _, _ in .systemBlue }

        let pptxData = try PowerPointExporter.makePPTX(
            slides: [
                FlashcardSlide(word: "apple", imageData: image1),
                FlashcardSlide(word: "banana", imageData: image2),
                FlashcardSlide(word: "cherry", imageData: image3)
            ],
            paddingPixels: 12
        )

        let workDir = try makeTempDirectory()
        let pptxURL = workDir.appendingPathComponent("cards.pptx")
        try pptxData.write(to: pptxURL)
        let outputFolder = workDir.appendingPathComponent("extracted")

        var loggedLines: [String] = []
        let writtenURLs = try PPTXImageExtractor.extractImages(from: pptxURL, to: outputFolder) { line in
            loggedLines.append(line)
        }

        XCTAssertEqual(writtenURLs.count, 3)
        XCTAssertEqual(writtenURLs.map { $0.lastPathComponent }, [
            "slide001_img01.png",
            "slide002_img01.png",
            "slide003_img01.png"
        ])
        XCTAssertEqual(loggedLines.count, 3)

        let expectedData = [image1, image2, image3]
        for (url, expected) in zip(writtenURLs, expectedData) {
            let written = try Data(contentsOf: url)
            XCTAssertEqual(written, expected)
        }
    }

    func testThrowsForInvalidArchive() throws {
        let workDir = try makeTempDirectory()
        let invalidURL = workDir.appendingPathComponent("not-a-pptx.pptx")
        try Data([0x00, 0x01, 0x02, 0x03, 0x04]).write(to: invalidURL)

        XCTAssertThrowsError(
            try PPTXImageExtractor.extractImages(from: invalidURL, to: workDir.appendingPathComponent("out"))
        ) { error in
            XCTAssertTrue(error is PPTXExtractionError)
        }
    }

}

private func makeTempDirectory() throws -> URL {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
    try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    return url
}
