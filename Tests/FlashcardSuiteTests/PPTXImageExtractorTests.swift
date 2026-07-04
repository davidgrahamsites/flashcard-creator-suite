import AppKit
import Foundation
import XCTest
import ZIPFoundation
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

    /// Slides must extract in p:sldIdLst (display) order, not slide-filename order:
    /// here slide2.xml is listed first, so its image must come out as slide001.
    func testHonorsPresentationSlideOrder() throws {
        let redImage = Data([0xAA, 0xBB, 0xCC, 0x01])
        let blueImage = Data([0xDD, 0xEE, 0xFF, 0x02])

        let workDir = try makeTempDirectory()
        let pptxURL = workDir.appendingPathComponent("reordered.pptx")
        let archive = try Archive(url: pptxURL, accessMode: .create)

        let parts: [(String, String)] = [
            ("ppt/presentation.xml", """
            <p:presentation xmlns:p="p" xmlns:r="r"><p:sldIdLst>\
            <p:sldId id="257" r:id="rId2"/><p:sldId id="256" r:id="rId1"/>\
            </p:sldIdLst></p:presentation>
            """),
            ("ppt/_rels/presentation.xml.rels", """
            <Relationships><Relationship Id="rId1" Type="slide" Target="slides/slide1.xml"/>\
            <Relationship Id="rId2" Type="slide" Target="slides/slide2.xml"/></Relationships>
            """),
            ("ppt/slides/slide1.xml", #"<p:sld><a:blip r:embed="rIdA"/></p:sld>"#),
            ("ppt/slides/slide2.xml", #"<p:sld><a:blip r:embed="rIdB"/></p:sld>"#),
            ("ppt/slides/_rels/slide1.xml.rels", """
            <Relationships><Relationship Id="rIdA" Type="image" Target="../media/image1.png"/></Relationships>
            """),
            ("ppt/slides/_rels/slide2.xml.rels", """
            <Relationships><Relationship Id="rIdB" Type="image" Target="../media/image2.png"/></Relationships>
            """)
        ]
        for (path, xml) in parts {
            try addEntry(path: path, data: Data(xml.utf8), to: archive)
        }
        try addEntry(path: "ppt/media/image1.png", data: redImage, to: archive)
        try addEntry(path: "ppt/media/image2.png", data: blueImage, to: archive)

        let outputFolder = workDir.appendingPathComponent("extracted")
        let writtenURLs = try PPTXImageExtractor.extractImages(from: pptxURL, to: outputFolder)

        XCTAssertEqual(writtenURLs.map { $0.lastPathComponent }, [
            "slide001_img01.png",
            "slide002_img01.png"
        ])
        XCTAssertEqual(try Data(contentsOf: writtenURLs[0]), blueImage, "slide2 is listed first in sldIdLst")
        XCTAssertEqual(try Data(contentsOf: writtenURLs[1]), redImage)
    }

    private func addEntry(path: String, data: Data, to archive: Archive) throws {
        try archive.addEntry(
            with: path,
            type: .file,
            uncompressedSize: Int64(data.count),
            provider: { position, size in
                data.subdata(in: Int(position)..<Int(position) + size)
            }
        )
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
