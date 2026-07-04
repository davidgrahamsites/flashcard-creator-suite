import Foundation
import ZIPFoundation

/// Errors thrown by ``PPTXImageExtractor``.
public enum PPTXExtractionError: LocalizedError {
    case unreadableArchive
    case noSlidesFound

    public var errorDescription: String? {
        switch self {
        case .unreadableArchive:
            return "The file could not be read as a valid .pptx archive."
        case .noSlidesFound:
            return "No slides were found in the presentation."
        }
    }
}

/// Extracts every embedded picture from a .pptx file into a folder.
///
/// A Swift port of the small Python "extractimage" utility: it walks the
/// slides in order, and within each slide the pictures in the order they
/// appear, writing one file per picture reference.
public enum PPTXImageExtractor {
    /// Extracts all pictures embedded on slides of a .pptx.
    /// Files are named slide001_img01.<ext>, slide001_img02.<ext>, slide002_img01.<ext>, …
    /// (slide order, then image order within the slide; extension preserved from the media part).
    /// `log` receives one human-readable line per written file (used by a UI log pane).
    /// Returns the written file URLs in naming order.
    public static func extractImages(
        from pptxURL: URL,
        to folder: URL,
        log: ((String) -> Void)? = nil
    ) throws -> [URL] {
        let archive: Archive
        do {
            archive = try Archive(url: pptxURL, accessMode: .read)
        } catch {
            throw PPTXExtractionError.unreadableArchive
        }

        let slidePaths = try orderedSlidePaths(in: archive)
        guard !slidePaths.isEmpty else {
            throw PPTXExtractionError.noSlidesFound
        }

        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)

        var writtenURLs: [URL] = []

        for (offset, slidePath) in slidePaths.enumerated() {
            let slideIndex = offset + 1
            let slideDirectory = (slidePath as NSString).deletingLastPathComponent
            let slideFileName = (slidePath as NSString).lastPathComponent
            let relsPath = "\(slideDirectory)/_rels/\(slideFileName).rels"

            guard let slideXML = try extractText(path: slidePath, from: archive) else { continue }
            let relationships: [String: String]
            if let relsXML = try extractText(path: relsPath, from: archive) {
                relationships = parseRelationships(fromXML: relsXML)
            } else {
                relationships = [:]
            }

            let embeddedRIds = embeddedRelationshipIds(inSlideXML: slideXML)

            var imageNumber = 0
            for rId in embeddedRIds {
                guard let target = relationships[rId] else { continue }
                let mediaPath = resolvedPath(forTarget: target, relativeToDirectory: slideDirectory)
                guard let data = try extractData(path: mediaPath, from: archive) else { continue }

                imageNumber += 1
                let ext = (mediaPath as NSString).pathExtension
                let fileName = String(
                    format: "slide%03d_img%02d.%@",
                    slideIndex,
                    imageNumber,
                    ext.isEmpty ? "png" : ext
                )
                let outputURL = folder.appendingPathComponent(fileName)
                try data.write(to: outputURL)
                writtenURLs.append(outputURL)
                log?("Wrote \(fileName)")
            }
        }

        return writtenURLs
    }
}

private extension PPTXImageExtractor {
    /// Slide part paths in the order the presentation displays them: `p:sldIdLst`
    /// in ppt/presentation.xml resolved through ppt/_rels/presentation.xml.rels.
    /// Falls back to numeric slide-filename order when either part is missing.
    static func orderedSlidePaths(in archive: Archive) throws -> [String] {
        if let presentationXML = try extractText(path: "ppt/presentation.xml", from: archive),
           let relsXML = try extractText(path: "ppt/_rels/presentation.xml.rels", from: archive) {
            let relationships = parseRelationships(fromXML: relsXML)
            let orderedIds = slideIdListRelationshipIds(inPresentationXML: presentationXML)
            let paths = orderedIds.compactMap { relationships[$0] }
                .map { resolvedPath(forTarget: $0, relativeToDirectory: "ppt") }
            if !paths.isEmpty { return paths }
        }
        return archive.compactMap { slideNumber(fromEntryPath: $0.path) }
            .sorted()
            .map { "ppt/slides/slide\($0).xml" }
    }

    /// Returns the `r:id` values of `<p:sldId>` elements in document order.
    static func slideIdListRelationshipIds(inPresentationXML xml: String) -> [String] {
        guard let regex = try? NSRegularExpression(pattern: "<p:sldId\\b[^>]*r:id=\"([^\"]+)\"") else { return [] }
        let nsXML = xml as NSString
        let matches = regex.matches(in: xml, range: NSRange(location: 0, length: nsXML.length))
        return matches.map { nsXML.substring(with: $0.range(at: 1)) }
    }

    /// Matches "ppt/slides/slideN.xml" (not the "_rels" companion files), returning N.
    static func slideNumber(fromEntryPath path: String) -> Int? {
        let prefix = "ppt/slides/slide"
        let suffix = ".xml"
        guard path.hasPrefix(prefix), path.hasSuffix(suffix), !path.contains("_rels") else {
            return nil
        }
        let start = path.index(path.startIndex, offsetBy: prefix.count)
        let end = path.index(path.endIndex, offsetBy: -suffix.count)
        guard start < end else { return nil }
        return Int(path[start..<end])
    }

    /// Returns the `r:embed="rIdX"` relationship ids from a slide's XML, in document order.
    static func embeddedRelationshipIds(inSlideXML xml: String) -> [String] {
        guard let regex = try? NSRegularExpression(pattern: "r:embed=\"([^\"]+)\"") else { return [] }
        let nsXML = xml as NSString
        let matches = regex.matches(in: xml, range: NSRange(location: 0, length: nsXML.length))
        return matches.map { nsXML.substring(with: $0.range(at: 1)) }
    }

    /// Parses a `.rels` file into a `[relationshipId: target]` map.
    static func parseRelationships(fromXML xml: String) -> [String: String] {
        guard
            let tagRegex = try? NSRegularExpression(pattern: "<Relationship\\b[^>]*/>"),
            let idRegex = try? NSRegularExpression(pattern: "Id=\"([^\"]+)\""),
            let targetRegex = try? NSRegularExpression(pattern: "Target=\"([^\"]+)\"")
        else {
            return [:]
        }

        let nsXML = xml as NSString
        var result: [String: String] = [:]
        for tagMatch in tagRegex.matches(in: xml, range: NSRange(location: 0, length: nsXML.length)) {
            let tag = nsXML.substring(with: tagMatch.range)
            let nsTag = tag as NSString
            let tagRange = NSRange(location: 0, length: nsTag.length)
            guard
                let idMatch = idRegex.firstMatch(in: tag, range: tagRange),
                let targetMatch = targetRegex.firstMatch(in: tag, range: tagRange)
            else {
                continue
            }
            let id = nsTag.substring(with: idMatch.range(at: 1))
            let target = nsTag.substring(with: targetMatch.range(at: 1))
            result[id] = target
        }
        return result
    }

    /// Resolves a relationship `Target` (e.g. "../media/image1.png") against the directory
    /// containing the referencing part (e.g. "ppt/slides") into an archive-relative path.
    static func resolvedPath(forTarget target: String, relativeToDirectory baseDirectory: String) -> String {
        if target.hasPrefix("/") {
            return String(target.dropFirst())
        }
        var components = baseDirectory.split(separator: "/").map(String.init)
        for component in target.split(separator: "/") {
            switch component {
            case ".":
                continue
            case "..":
                if !components.isEmpty { components.removeLast() }
            default:
                components.append(String(component))
            }
        }
        return components.joined(separator: "/")
    }

    static func extractData(path: String, from archive: Archive) throws -> Data? {
        guard let entry = archive[path] else { return nil }
        var data = Data()
        _ = try archive.extract(entry) { chunk in data.append(chunk) }
        return data
    }

    static func extractText(path: String, from archive: Archive) throws -> String? {
        guard let data = try extractData(path: path, from: archive) else { return nil }
        return String(decoding: data, as: UTF8.self)
    }
}
