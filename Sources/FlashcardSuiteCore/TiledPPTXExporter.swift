import AppKit
import Foundation
import ImageIO
import ZIPFoundation

/// Swift port of "PPT Image Tiler": one slide per input image, each slide
/// holding `tilesPerSlide` copies of that image tiled in a near-square grid.
/// Reuses the OOXML boilerplate approach from `PowerPointExporter` (hand-written
/// Content_Types / rels / presentation / slideMaster / slideLayout / theme XML),
/// duplicated locally since those helpers are private to that file.
public enum TiledPPTXExporter {
    /// Near-square grid for n tiles: cols = ceil(sqrt(n)), rows = ceil(n / cols).
    public static func computeGrid(tiles: Int) -> (rows: Int, cols: Int) {
        let n = max(1, tiles)
        let cols = Int(ceil(sqrt(Double(n))))
        let rows = Int(ceil(Double(n) / Double(cols)))
        return (rows: rows, cols: cols)
    }

    /// One slide per input image; each slide holds `tilesPerSlide` copies of that image
    /// in a computeGrid layout with 0.2 inch padding around and between cells,
    /// each copy aspect-fit scaled and centered in its cell.
    /// Input Data may be PNG or JPEG; anything else is normalized to PNG.
    /// tilesPerSlide is clamped to 1...30.
    public static func makeTiledPPTX(
        images: [Data],
        tilesPerSlide: Int,
        orientation: PowerPointSlideOrientation
    ) throws -> Data {
        guard !images.isEmpty else {
            throw TiledPPTXExporterError.noImages
        }

        let tileCount = min(30, max(1, tilesPerSlide))
        let grid = computeGrid(tiles: tileCount)

        let normalizedImages = images.map { data -> (data: Data, ext: String, width: Int, height: Int) in
            let (normData, ext) = normalizedImageData(data)
            let size = imagePixelSize(from: normData)
            return (normData, ext, size.width, size.height)
        }

        let archive = try Archive(accessMode: .create)

        try addXML(contentTypesXML(slideCount: normalizedImages.count), path: "[Content_Types].xml", to: archive)
        try addXML(packageRelationshipsXML(), path: "_rels/.rels", to: archive)
        try addXML(corePropertiesXML(), path: "docProps/core.xml", to: archive)
        try addXML(appPropertiesXML(slideCount: normalizedImages.count, orientation: orientation), path: "docProps/app.xml", to: archive)

        try addXML(presentationXML(slideCount: normalizedImages.count, orientation: orientation), path: "ppt/presentation.xml", to: archive)
        try addXML(presentationRelationshipsXML(slideCount: normalizedImages.count), path: "ppt/_rels/presentation.xml.rels", to: archive)
        try addXML(slideMasterXML(), path: "ppt/slideMasters/slideMaster1.xml", to: archive)
        try addXML(slideMasterRelationshipsXML(), path: "ppt/slideMasters/_rels/slideMaster1.xml.rels", to: archive)
        try addXML(slideLayoutXML(), path: "ppt/slideLayouts/slideLayout1.xml", to: archive)
        try addXML(slideLayoutRelationshipsXML(), path: "ppt/slideLayouts/_rels/slideLayout1.xml.rels", to: archive)
        try addXML(themeXML(), path: "ppt/theme/theme1.xml", to: archive)

        for (offset, image) in normalizedImages.enumerated() {
            let index = offset + 1
            let imagePath = "ppt/media/image\(index).\(image.ext)"
            try addFile(image.data, path: imagePath, to: archive)

            let frames = tileFrames(
                tileCount: tileCount,
                grid: grid,
                imageWidth: image.width,
                imageHeight: image.height,
                orientation: orientation
            )
            try addXML(
                slideXML(frames: frames, imageRelationshipId: "rId2"),
                path: "ppt/slides/slide\(index).xml",
                to: archive
            )
            try addXML(slideRelationshipsXML(imageFileName: "image\(index).\(image.ext)"), path: "ppt/slides/_rels/slide\(index).xml.rels", to: archive)
        }

        guard let data = archive.data else {
            throw TiledPPTXExporterError.archiveCreationFailed
        }
        return data
    }
}

public enum TiledPPTXExporterError: LocalizedError {
    case noImages
    case archiveCreationFailed

    public var errorDescription: String? {
        switch self {
        case .noImages:
            return "No images were provided to tile into a PowerPoint presentation."
        case .archiveCreationFailed:
            return "Failed to assemble the tiled PowerPoint (.pptx) archive."
        }
    }
}

/// One counting-game slide: an image tiled `copies` times so a kid can count
/// the objects on the slide. Ported from "Math Game Picture Tiler" (Python/PyQt6).
public struct CountingSlide: Sendable {
    public let imageData: Data
    /// Clamped 1...16 by `makeCountingPPTX`, matching the original app's spinbox range.
    public let copies: Int

    public init(imageData: Data, copies: Int) {
        self.imageData = imageData
        self.copies = copies
    }
}

extension TiledPPTXExporter {
    /// Preset counting-game grid (rows, cols) for n copies, matching the Python
    /// original's `calculate_grid_layout`: 1->(1,1), 2->(1,2), 3->(1,3), 4->(2,2),
    /// 5-6->(2,3), 7-9->(3,3), 10-12->(3,4), 13-16->(4,4); beyond that, a
    /// roughly square grid via ceil(sqrt(n)).
    public static func countingGrid(copies: Int) -> (rows: Int, cols: Int) {
        let n = max(1, copies)
        switch n {
        case 1:
            return (1, 1)
        case 2:
            return (1, 2)
        case 3:
            return (1, 3)
        case 4:
            return (2, 2)
        case 5, 6:
            return (2, 3)
        case 7...9:
            return (3, 3)
        case 10...12:
            return (3, 4)
        case 13...16:
            return (4, 4)
        default:
            let cols = Int(ceil(sqrt(Double(n))))
            let rows = Int(ceil(Double(n) / Double(cols)))
            return (rows: rows, cols: cols)
        }
    }

    /// One slide per `CountingSlide`, each holding its own `copies` count of
    /// that image in a `countingGrid` layout with 0.25in margins around the
    /// slide and 0.1in gaps between cells, aspect-fit and centered per cell.
    public static func makeCountingPPTX(
        slides: [CountingSlide],
        orientation: PowerPointSlideOrientation
    ) throws -> Data {
        guard !slides.isEmpty else {
            throw TiledPPTXExporterError.noImages
        }

        let normalizedSlides = slides.map { slide -> (data: Data, ext: String, width: Int, height: Int, copies: Int) in
            let (normData, ext) = normalizedImageData(slide.imageData)
            let size = imagePixelSize(from: normData)
            let copies = min(16, max(1, slide.copies))
            return (normData, ext, size.width, size.height, copies)
        }

        let archive = try Archive(accessMode: .create)

        try addXML(contentTypesXML(slideCount: normalizedSlides.count), path: "[Content_Types].xml", to: archive)
        try addXML(packageRelationshipsXML(), path: "_rels/.rels", to: archive)
        try addXML(corePropertiesXML(), path: "docProps/core.xml", to: archive)
        try addXML(appPropertiesXML(slideCount: normalizedSlides.count, orientation: orientation), path: "docProps/app.xml", to: archive)

        try addXML(presentationXML(slideCount: normalizedSlides.count, orientation: orientation), path: "ppt/presentation.xml", to: archive)
        try addXML(presentationRelationshipsXML(slideCount: normalizedSlides.count), path: "ppt/_rels/presentation.xml.rels", to: archive)
        try addXML(slideMasterXML(), path: "ppt/slideMasters/slideMaster1.xml", to: archive)
        try addXML(slideMasterRelationshipsXML(), path: "ppt/slideMasters/_rels/slideMaster1.xml.rels", to: archive)
        try addXML(slideLayoutXML(), path: "ppt/slideLayouts/slideLayout1.xml", to: archive)
        try addXML(slideLayoutRelationshipsXML(), path: "ppt/slideLayouts/_rels/slideLayout1.xml.rels", to: archive)
        try addXML(themeXML(), path: "ppt/theme/theme1.xml", to: archive)

        for (offset, slide) in normalizedSlides.enumerated() {
            let index = offset + 1
            let imagePath = "ppt/media/image\(index).\(slide.ext)"
            try addFile(slide.data, path: imagePath, to: archive)

            let grid = countingGrid(copies: slide.copies)
            let frames = countingFrames(
                copies: slide.copies,
                grid: grid,
                imageWidth: slide.width,
                imageHeight: slide.height,
                orientation: orientation
            )
            try addXML(
                slideXML(frames: frames, imageRelationshipId: "rId2"),
                path: "ppt/slides/slide\(index).xml",
                to: archive
            )
            try addXML(slideRelationshipsXML(imageFileName: "image\(index).\(slide.ext)"), path: "ppt/slides/_rels/slide\(index).xml.rels", to: archive)
        }

        guard let data = archive.data else {
            throw TiledPPTXExporterError.archiveCreationFailed
        }
        return data
    }
}

// MARK: - Layout

private extension TiledPPTXExporter {
    static let slideWidthEMU = 7_772_400
    static let slideHeightEMU = 10_058_400
    static let paddingEMU = 182_880 // 0.2in * 914400 EMU/inch
    static let countingMarginEMU = 228_600 // 0.25in * 914400 EMU/inch
    static let countingGapEMU = 91_440 // 0.1in * 914400 EMU/inch

    struct TileFrame {
        let x: Int
        let y: Int
        let width: Int
        let height: Int
    }

    static func slideSize(for orientation: PowerPointSlideOrientation) -> (width: Int, height: Int) {
        switch orientation {
        case .portrait:
            return (slideWidthEMU, slideHeightEMU)
        case .landscape:
            return (slideHeightEMU, slideWidthEMU)
        }
    }

    /// Row-major frames for the first `tileCount` cells of the grid, each cell
    /// sized by even padding around and between cells, with the image aspect-fit
    /// and centered inside its cell.
    static func tileFrames(
        tileCount: Int,
        grid: (rows: Int, cols: Int),
        imageWidth: Int,
        imageHeight: Int,
        orientation: PowerPointSlideOrientation
    ) -> [TileFrame] {
        let slide = slideSize(for: orientation)
        let rows = grid.rows
        let cols = grid.cols
        let pad = Double(paddingEMU)
        let cellWidth = (Double(slide.width) - Double(cols + 1) * pad) / Double(cols)
        let cellHeight = (Double(slide.height) - Double(rows + 1) * pad) / Double(rows)
        let imgWidth = max(1.0, Double(imageWidth))
        let imgHeight = max(1.0, Double(imageHeight))
        let scale = min(cellWidth / imgWidth, cellHeight / imgHeight)
        let fittedWidth = imgWidth * scale
        let fittedHeight = imgHeight * scale

        var frames: [TileFrame] = []
        frames.reserveCapacity(tileCount)
        outer: for row in 0..<rows {
            for col in 0..<cols {
                let index = (row * cols) + col
                guard index < tileCount else { break outer }
                let cellX = pad + (Double(col) * (cellWidth + pad))
                let cellY = pad + (Double(row) * (cellHeight + pad))
                let x = cellX + ((cellWidth - fittedWidth) / 2)
                let y = cellY + ((cellHeight - fittedHeight) / 2)
                frames.append(
                    TileFrame(
                        x: Int(x.rounded()),
                        y: Int(y.rounded()),
                        width: max(1, Int(fittedWidth.rounded())),
                        height: max(1, Int(fittedHeight.rounded()))
                    )
                )
            }
        }
        return frames
    }

    /// Row-major frames for the first `copies` cells of the grid, sized with
    /// a fixed 0.25in margin around the slide and 0.1in gaps between cells,
    /// image aspect-fit and centered inside its cell. Uses the Python
    /// original's `create_presentation` layout formulas on the suite's
    /// Letter (8.5x11in) slide size.
    static func countingFrames(
        copies: Int,
        grid: (rows: Int, cols: Int),
        imageWidth: Int,
        imageHeight: Int,
        orientation: PowerPointSlideOrientation
    ) -> [TileFrame] {
        let slide = slideSize(for: orientation)
        let rows = grid.rows
        let cols = grid.cols
        let margin = Double(countingMarginEMU)
        let gap = Double(countingGapEMU)
        let availableWidth = Double(slide.width) - (2 * margin) - (Double(cols - 1) * gap)
        let availableHeight = Double(slide.height) - (2 * margin) - (Double(rows - 1) * gap)
        let cellWidth = availableWidth / Double(cols)
        let cellHeight = availableHeight / Double(rows)
        let imgWidth = max(1.0, Double(imageWidth))
        let imgHeight = max(1.0, Double(imageHeight))
        let aspect = imgWidth / imgHeight

        // Width-first fit, matching calculate_fitted_dimensions.
        var fittedWidth = cellWidth
        var fittedHeight = fittedWidth / aspect
        if fittedHeight > cellHeight {
            fittedHeight = cellHeight
            fittedWidth = fittedHeight * aspect
        }

        var frames: [TileFrame] = []
        frames.reserveCapacity(copies)
        outer: for row in 0..<rows {
            for col in 0..<cols {
                let index = (row * cols) + col
                guard index < copies else { break outer }
                let cellLeft = margin + (Double(col) * (cellWidth + gap))
                let cellTop = margin + (Double(row) * (cellHeight + gap))
                let left = cellLeft + ((cellWidth - fittedWidth) / 2)
                let top = cellTop + ((cellHeight - fittedHeight) / 2)
                frames.append(
                    TileFrame(
                        x: Int(left.rounded()),
                        y: Int(top.rounded()),
                        width: max(1, Int(fittedWidth.rounded())),
                        height: max(1, Int(fittedHeight.rounded()))
                    )
                )
            }
        }
        return frames
    }
}

// MARK: - Image normalization

private extension TiledPPTXExporter {
    /// Passes PNG/JPEG data through unchanged; normalizes anything else to PNG.
    static func normalizedImageData(_ data: Data) -> (data: Data, ext: String) {
        if let source = CGImageSourceCreateWithData(data as CFData, nil),
           let type = CGImageSourceGetType(source) {
            switch type as String {
            case "public.png":
                return (data, "png")
            case "public.jpeg":
                return (data, "jpg")
            default:
                break
            }
        }
        return (pngData(from: data) ?? data, "png")
    }

    static func pngData(from data: Data) -> Data? {
        guard let image = NSImage(data: data),
              let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil)
        else {
            return nil
        }
        return NSBitmapImageRep(cgImage: cgImage).representation(using: .png, properties: [:])
    }

    static func imagePixelSize(from data: Data) -> (width: Int, height: Int) {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = properties[kCGImagePropertyPixelWidth] as? Int,
              let height = properties[kCGImagePropertyPixelHeight] as? Int
        else {
            return (width: 1, height: 1)
        }
        return (width: max(1, width), height: max(1, height))
    }
}

// MARK: - OOXML boilerplate

private extension TiledPPTXExporter {
    static func addXML(_ xml: String, path: String, to archive: Archive) throws {
        try addFile(Data(xml.utf8), path: path, to: archive)
    }

    static func addFile(_ data: Data, path: String, to archive: Archive) throws {
        try archive.addEntry(
            with: path,
            type: .file,
            uncompressedSize: Int64(data.count),
            compressionMethod: .deflate
        ) { position, size in
            let start = Int(position)
            guard start < data.count else { return Data() }
            let end = min(start + size, data.count)
            return data.subdata(in: start..<end)
        }
    }

    static func contentTypesXML(slideCount: Int) -> String {
        let slideOverrides = (1...slideCount).map { index in
            """
            <Override PartName="/ppt/slides/slide\(index).xml" ContentType="application/vnd.openxmlformats-officedocument.presentationml.slide+xml"/>
            """
        }.joined(separator: "\n")

        return """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">
          <Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>
          <Default Extension="xml" ContentType="application/xml"/>
          <Default Extension="png" ContentType="image/png"/>
          <Default Extension="jpg" ContentType="image/jpeg"/>
          <Override PartName="/docProps/app.xml" ContentType="application/vnd.openxmlformats-officedocument.extended-properties+xml"/>
          <Override PartName="/docProps/core.xml" ContentType="application/vnd.openxmlformats-package.core-properties+xml"/>
          <Override PartName="/ppt/presentation.xml" ContentType="application/vnd.openxmlformats-officedocument.presentationml.presentation.main+xml"/>
          <Override PartName="/ppt/slideMasters/slideMaster1.xml" ContentType="application/vnd.openxmlformats-officedocument.presentationml.slideMaster+xml"/>
          <Override PartName="/ppt/slideLayouts/slideLayout1.xml" ContentType="application/vnd.openxmlformats-officedocument.presentationml.slideLayout+xml"/>
          <Override PartName="/ppt/theme/theme1.xml" ContentType="application/vnd.openxmlformats-officedocument.theme+xml"/>
        \(slideOverrides)
        </Types>
        """
    }

    static func packageRelationshipsXML() -> String {
        """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
          <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="ppt/presentation.xml"/>
          <Relationship Id="rId2" Type="http://schemas.openxmlformats.org/package/2006/relationships/metadata/core-properties" Target="docProps/core.xml"/>
          <Relationship Id="rId3" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/extended-properties" Target="docProps/app.xml"/>
        </Relationships>
        """
    }

    static func corePropertiesXML() -> String {
        """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <cp:coreProperties xmlns:cp="http://schemas.openxmlformats.org/package/2006/metadata/core-properties" xmlns:dc="http://purl.org/dc/elements/1.1/" xmlns:dcterms="http://purl.org/dc/terms/" xmlns:dcmitype="http://purl.org/dc/dcmitype/" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance">
          <dc:title>Tiled Images</dc:title>
          <dc:creator>ClipartBrowser</dc:creator>
          <cp:lastModifiedBy>ClipartBrowser</cp:lastModifiedBy>
        </cp:coreProperties>
        """
    }

    static func appPropertiesXML(slideCount: Int, orientation: PowerPointSlideOrientation) -> String {
        """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <Properties xmlns="http://schemas.openxmlformats.org/officeDocument/2006/extended-properties" xmlns:vt="http://schemas.openxmlformats.org/officeDocument/2006/docPropsVTypes">
          <Application>ClipartBrowser</Application>
          <PresentationFormat>Letter \(orientation.displayName)</PresentationFormat>
          <Slides>\(slideCount)</Slides>
        </Properties>
        """
    }

    static func presentationXML(slideCount: Int, orientation: PowerPointSlideOrientation) -> String {
        let slideSize = slideSize(for: orientation)
        let slideIds = (1...slideCount).map { index in
            """
              <p:sldId id="\(255 + index)" r:id="rId\(index + 1)"/>
            """
        }.joined(separator: "\n")

        return """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <p:presentation xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships" xmlns:p="http://schemas.openxmlformats.org/presentationml/2006/main">
          <p:sldMasterIdLst>
            <p:sldMasterId id="2147483648" r:id="rId1"/>
          </p:sldMasterIdLst>
          <p:sldIdLst>
        \(slideIds)
          </p:sldIdLst>
          <p:sldSz cx="\(slideSize.width)" cy="\(slideSize.height)" type="letter"/>
          <p:notesSz cx="6858000" cy="9144000"/>
        </p:presentation>
        """
    }

    static func presentationRelationshipsXML(slideCount: Int) -> String {
        let slideRelationships = (1...slideCount).map { index in
            """
            <Relationship Id="rId\(index + 1)" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/slide" Target="slides/slide\(index).xml"/>
            """
        }.joined(separator: "\n")

        return """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
          <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/slideMaster" Target="slideMasters/slideMaster1.xml"/>
        \(slideRelationships)
        </Relationships>
        """
    }

    static func slideXML(frames: [TileFrame], imageRelationshipId: String) -> String {
        let pics = frames.enumerated().map { offset, frame -> String in
            let shapeId = offset + 2
            return """
              <p:pic>
                <p:nvPicPr>
                  <p:cNvPr id="\(shapeId)" name="Tile \(shapeId - 1)"/>
                  <p:cNvPicPr/>
                  <p:nvPr/>
                </p:nvPicPr>
                <p:blipFill>
                  <a:blip r:embed="\(imageRelationshipId)"/>
                  <a:stretch>
                    <a:fillRect/>
                  </a:stretch>
                </p:blipFill>
                <p:spPr>
                  <a:xfrm>
                    <a:off x="\(frame.x)" y="\(frame.y)"/>
                    <a:ext cx="\(frame.width)" cy="\(frame.height)"/>
                  </a:xfrm>
                  <a:prstGeom prst="rect">
                    <a:avLst/>
                  </a:prstGeom>
                </p:spPr>
              </p:pic>
            """
        }.joined(separator: "\n")

        return """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <p:sld xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships" xmlns:p="http://schemas.openxmlformats.org/presentationml/2006/main">
          <p:cSld>
            <p:spTree>
              <p:nvGrpSpPr>
                <p:cNvPr id="1" name=""/>
                <p:cNvGrpSpPr/>
                <p:nvPr/>
              </p:nvGrpSpPr>
              <p:grpSpPr>
                <a:xfrm>
                  <a:off x="0" y="0"/>
                  <a:ext cx="0" cy="0"/>
                  <a:chOff x="0" y="0"/>
                  <a:chExt cx="0" cy="0"/>
                </a:xfrm>
              </p:grpSpPr>
        \(pics)
            </p:spTree>
          </p:cSld>
          <p:clrMapOvr>
            <a:masterClrMapping/>
          </p:clrMapOvr>
        </p:sld>
        """
    }

    static func slideRelationshipsXML(imageFileName: String) -> String {
        """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
          <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/slideLayout" Target="../slideLayouts/slideLayout1.xml"/>
          <Relationship Id="rId2" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/image" Target="../media/\(imageFileName)"/>
        </Relationships>
        """
    }

    static func slideMasterXML() -> String {
        """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <p:sldMaster xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships" xmlns:p="http://schemas.openxmlformats.org/presentationml/2006/main">
          <p:cSld>
            <p:bg>
              <p:bgPr>
                <a:solidFill>
                  <a:srgbClr val="FFFFFF"/>
                </a:solidFill>
              </p:bgPr>
            </p:bg>
            <p:spTree>
              <p:nvGrpSpPr>
                <p:cNvPr id="1" name=""/>
                <p:cNvGrpSpPr/>
                <p:nvPr/>
              </p:nvGrpSpPr>
              <p:grpSpPr>
                <a:xfrm>
                  <a:off x="0" y="0"/>
                  <a:ext cx="0" cy="0"/>
                  <a:chOff x="0" y="0"/>
                  <a:chExt cx="0" cy="0"/>
                </a:xfrm>
              </p:grpSpPr>
            </p:spTree>
          </p:cSld>
          <p:clrMap bg1="lt1" tx1="dk1" bg2="lt2" tx2="dk2" accent1="accent1" accent2="accent2" accent3="accent3" accent4="accent4" accent5="accent5" accent6="accent6" hlink="hlink" folHlink="folHlink"/>
          <p:sldLayoutIdLst>
            <p:sldLayoutId id="2147483649" r:id="rId1"/>
          </p:sldLayoutIdLst>
          <p:txStyles>
            <p:titleStyle/>
            <p:bodyStyle/>
            <p:otherStyle/>
          </p:txStyles>
        </p:sldMaster>
        """
    }

    static func slideMasterRelationshipsXML() -> String {
        """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
          <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/slideLayout" Target="../slideLayouts/slideLayout1.xml"/>
          <Relationship Id="rId2" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/theme" Target="../theme/theme1.xml"/>
        </Relationships>
        """
    }

    static func slideLayoutXML() -> String {
        """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <p:sldLayout xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships" xmlns:p="http://schemas.openxmlformats.org/presentationml/2006/main" type="blank" preserve="1">
          <p:cSld name="Blank">
            <p:spTree>
              <p:nvGrpSpPr>
                <p:cNvPr id="1" name=""/>
                <p:cNvGrpSpPr/>
                <p:nvPr/>
              </p:nvGrpSpPr>
              <p:grpSpPr>
                <a:xfrm>
                  <a:off x="0" y="0"/>
                  <a:ext cx="0" cy="0"/>
                  <a:chOff x="0" y="0"/>
                  <a:chExt cx="0" cy="0"/>
                </a:xfrm>
              </p:grpSpPr>
            </p:spTree>
          </p:cSld>
          <p:clrMapOvr>
            <a:masterClrMapping/>
          </p:clrMapOvr>
        </p:sldLayout>
        """
    }

    static func slideLayoutRelationshipsXML() -> String {
        """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
          <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/slideMaster" Target="../slideMasters/slideMaster1.xml"/>
        </Relationships>
        """
    }

    static func themeXML() -> String {
        """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <a:theme xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" name="ClipartBrowser">
          <a:themeElements>
            <a:clrScheme name="ClipartBrowser">
              <a:dk1><a:srgbClr val="1F2937"/></a:dk1>
              <a:lt1><a:srgbClr val="FFFFFF"/></a:lt1>
              <a:dk2><a:srgbClr val="374151"/></a:dk2>
              <a:lt2><a:srgbClr val="F9FAFB"/></a:lt2>
              <a:accent1><a:srgbClr val="2563EB"/></a:accent1>
              <a:accent2><a:srgbClr val="059669"/></a:accent2>
              <a:accent3><a:srgbClr val="F59E0B"/></a:accent3>
              <a:accent4><a:srgbClr val="DC2626"/></a:accent4>
              <a:accent5><a:srgbClr val="7C3AED"/></a:accent5>
              <a:accent6><a:srgbClr val="0891B2"/></a:accent6>
              <a:hlink><a:srgbClr val="2563EB"/></a:hlink>
              <a:folHlink><a:srgbClr val="7C3AED"/></a:folHlink>
            </a:clrScheme>
            <a:fontScheme name="ClipartBrowser">
              <a:majorFont>
                <a:latin typeface="Aptos Display"/>
                <a:ea typeface=""/>
                <a:cs typeface=""/>
              </a:majorFont>
              <a:minorFont>
                <a:latin typeface="Aptos"/>
                <a:ea typeface=""/>
                <a:cs typeface=""/>
              </a:minorFont>
            </a:fontScheme>
            <a:fmtScheme name="ClipartBrowser">
              <a:fillStyleLst>
                <a:solidFill><a:schemeClr val="phClr"/></a:solidFill>
                <a:solidFill><a:schemeClr val="phClr"/></a:solidFill>
                <a:solidFill><a:schemeClr val="phClr"/></a:solidFill>
              </a:fillStyleLst>
              <a:lnStyleLst>
                <a:ln w="9525"><a:solidFill><a:schemeClr val="phClr"/></a:solidFill></a:ln>
                <a:ln w="25400"><a:solidFill><a:schemeClr val="phClr"/></a:solidFill></a:ln>
                <a:ln w="38100"><a:solidFill><a:schemeClr val="phClr"/></a:solidFill></a:ln>
              </a:lnStyleLst>
              <a:effectStyleLst>
                <a:effectStyle><a:effectLst/></a:effectStyle>
                <a:effectStyle><a:effectLst/></a:effectStyle>
                <a:effectStyle><a:effectLst/></a:effectStyle>
              </a:effectStyleLst>
              <a:bgFillStyleLst>
                <a:solidFill><a:schemeClr val="phClr"/></a:solidFill>
                <a:solidFill><a:schemeClr val="phClr"/></a:solidFill>
                <a:solidFill><a:schemeClr val="phClr"/></a:solidFill>
              </a:bgFillStyleLst>
            </a:fmtScheme>
          </a:themeElements>
        </a:theme>
        """
    }
}
