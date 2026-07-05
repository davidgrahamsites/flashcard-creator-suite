import Foundation

/// One record of the user's verdict on a candidate word in the review pane:
/// whether the extractor proposed it (`wasAutoExtracted`) and whether the user
/// kept it (`accepted`). Accumulated locally, these pairs are the training data
/// for a future on-device model that learns which words this user treats as
/// vocabulary. See [[vocabulary-extractor]].
public struct VocabularyDecision: Codable, Sendable, Equatable {
    public let term: String
    public let accepted: Bool
    public let wasAutoExtracted: Bool
    public let sourceLine: Int
    public let timestamp: Date

    public init(
        term: String,
        accepted: Bool,
        wasAutoExtracted: Bool,
        sourceLine: Int,
        timestamp: Date = Date()
    ) {
        self.term = term
        self.accepted = accepted
        self.wasAutoExtracted = wasAutoExtracted
        self.sourceLine = sourceLine
        self.timestamp = timestamp
    }
}

/// Append-only local log of vocabulary confirm/reject decisions, stored as
/// newline-delimited JSON (JSONL) in Application Support. Fire-and-forget and
/// fully offline; logging must never disrupt the workflow, so all errors are
/// swallowed.
public enum VocabularyDecisionLog {
    private static let queue = DispatchQueue(label: "com.flashcardcreatorsuite.vocabulary-decision-log")

    /// `~/Library/Application Support/FlashcardCreatorSuite/vocabulary-decisions.jsonl`
    public static var fileURL: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("FlashcardCreatorSuite/vocabulary-decisions.jsonl")
    }

    /// Records decisions in the background. Returns immediately.
    public static func record(_ decisions: [VocabularyDecision]) {
        guard !decisions.isEmpty else { return }
        let url = fileURL
        queue.async {
            try? append(decisions, to: url)
        }
    }

    /// Encodes decisions to newline-delimited JSON (one object per line). Pure.
    static func jsonl(for decisions: [VocabularyDecision]) throws -> String {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys]
        let lines = try decisions.map { decision -> String in
            String(decoding: try encoder.encode(decision), as: UTF8.self)
        }
        return lines.joined(separator: "\n") + "\n"
    }

    /// Appends decisions to `url`, creating the directory and file if needed.
    static func append(_ decisions: [VocabularyDecision], to url: URL) throws {
        let data = Data(try jsonl(for: decisions).utf8)
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        if let handle = try? FileHandle(forWritingTo: url) {
            defer { try? handle.close() }
            try handle.seekToEnd()
            try handle.write(contentsOf: data)
        } else {
            try data.write(to: url, options: .atomic)
        }
    }
}
