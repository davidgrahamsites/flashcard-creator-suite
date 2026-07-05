import XCTest
@testable import FlashcardSuiteCore

final class VocabularyDecisionLogTests: XCTestCase {
    func testAppendsOneJSONLinePerDecision() throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
            .appendingPathComponent("decisions.jsonl")

        let epoch = Date(timeIntervalSince1970: 0)
        try VocabularyDecisionLog.append(
            [VocabularyDecision(term: "habitat", accepted: true, wasAutoExtracted: true, sourceLine: 3, timestamp: epoch)],
            to: url
        )
        try VocabularyDecisionLog.append(
            [
                VocabularyDecision(term: "look at the picture", accepted: false, wasAutoExtracted: true, sourceLine: 4, timestamp: epoch),
                VocabularyDecision(term: "el niño", accepted: true, wasAutoExtracted: false, sourceLine: 0, timestamp: epoch)
            ],
            to: url
        )

        let contents = try String(contentsOf: url, encoding: .utf8)
        let lines = contents.split(separator: "\n").map(String.init)
        XCTAssertEqual(lines.count, 3, "each decision is appended as its own line")

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let decoded = try lines.map { try decoder.decode(VocabularyDecision.self, from: Data($0.utf8)) }

        XCTAssertEqual(decoded[0].term, "habitat")
        XCTAssertTrue(decoded[0].accepted)
        XCTAssertTrue(decoded[0].wasAutoExtracted)

        XCTAssertEqual(decoded[1].term, "look at the picture")
        XCTAssertFalse(decoded[1].accepted, "a dropped auto-extracted word is a negative signal")

        XCTAssertEqual(decoded[2].term, "el niño")
        XCTAssertFalse(decoded[2].wasAutoExtracted, "a manually added word is a positive signal the extractor missed")
    }
}
