import AppKit
import FlashcardSuiteCore
import SwiftUI
import UniformTypeIdentifiers

/// Swift port of "Math Game Picture Tiler": loads a set of images, each with
/// its own per-image "Copies" count (1-16), and exports one slide per image
/// holding that many copies so a kid can count the objects on the slide.
/// Left column: controls + per-image copies. Right: a live preview of the
/// selected image's slide using the exact placement math the exporter uses
/// on the suite's Letter (8.5x11in) slides - the original Python/PyQt6 app
/// had no live preview at all.
struct MathTilerView: View {
    @EnvironmentObject private var pipeline: PipelineState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var images: [MathTileItem] = []
    @State private var selectedImageID: UUID?
    @State private var orientation: PowerPointSlideOrientation = .landscape
    @State private var isExporting = false
    @State private var resultMessage: String?
    @State private var resultIsError = false

    private var selectedImage: MathTileItem? {
        images.first { $0.id == selectedImageID } ?? images.first
    }

    var body: some View {
        HStack(spacing: 0) {
            leftColumn
                .frame(width: 320)
            Divider()
            previewColumn
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .onAppear(perform: preloadFromPipeline)
    }

    // MARK: - Left column

    private var leftColumn: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Math Game Tiler")
                    .font(.title2.bold())
                Text("Counting-game slides: N copies of each picture.")
                    .foregroundStyle(.secondary)
                    .font(.callout)
            }

            controls

            HStack {
                Text("Images (\(images.count))")
                    .font(.headline)
                Spacer()
                Button("Add Images…", action: addImages)
            }

            if images.isEmpty {
                ContentUnavailableView("No Images", systemImage: "photo.stack", description: Text("Add images to build counting slides."))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List(selection: $selectedImageID) {
                    ForEach($images) { $item in
                        HStack(spacing: 8) {
                            thumbnail(for: item)
                                .frame(width: 36, height: 36)
                                .clipShape(RoundedRectangle(cornerRadius: 4))
                            Text(item.url.lastPathComponent)
                                .lineLimit(1)
                            Spacer()
                            Stepper(value: $item.copies, in: 1...16) {
                                EmptyView()
                            }
                            .labelsHidden()
                            TextField("Copies", value: $item.copies, format: .number)
                                .textFieldStyle(.roundedBorder)
                                .frame(width: 40)
                                .onChange(of: item.copies) { _, newValue in
                                    item.copies = min(16, max(1, newValue))
                                }
                        }
                        .tag(item.id)
                        .contextMenu {
                            Button("Remove", role: .destructive) {
                                remove(item)
                            }
                        }
                    }
                    .onDelete(perform: removeAtOffsets)
                }
                .listStyle(.inset)
            }

            resultBanner

            Button {
                createPowerPoint()
            } label: {
                if isExporting {
                    ProgressView().controlSize(.small)
                }
                Text("Create PowerPoint")
            }
            .buttonStyle(.borderedProminent)
            .disabled(images.isEmpty || isExporting)
            .frame(maxWidth: .infinity)
        }
        .animation(Motion.easeOut(0.2, reduced: reduceMotion), value: resultMessage)
        .padding(16)
    }

    private var controls: some View {
        HStack {
            Text("Orientation")
            Spacer()
            Picker("Orientation", selection: $orientation) {
                ForEach(PowerPointSlideOrientation.allCases) { o in
                    Text(o.displayName).tag(o)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(width: 180)
        }
    }

    @ViewBuilder
    private var resultBanner: some View {
        if let resultMessage {
            Text(resultMessage)
                .font(.callout)
                .foregroundStyle(resultIsError ? .red : .green)
                .lineLimit(2)
                .transition(.opacity)
        }
    }

    private func thumbnail(for item: MathTileItem) -> some View {
        Group {
            if let image = NSImage(contentsOf: item.url) {
                Image(nsImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                Image(systemName: "exclamationmark.triangle")
                    .foregroundStyle(.secondary)
            }
        }
    }

    // MARK: - Preview column

    private var previewColumn: some View {
        VStack {
            if let selectedImage {
                GeometryReader { geo in
                    let inches = CountingSlideInches.size(for: orientation)
                    let slideSize = fittedSlideSize(in: geo.size, aspect: inches.width / inches.height)

                    ZStack {
                        RoundedRectangle(cornerRadius: 6)
                            .fill(.white)
                            .frame(width: slideSize.width, height: slideSize.height)
                            .shadow(radius: 6)

                        CountingGridPreview(
                            imageURL: selectedImage.url,
                            copies: selectedImage.copies,
                            orientation: orientation,
                            slideSize: slideSize
                        )
                        .frame(width: slideSize.width, height: slideSize.height)
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                    }
                    .frame(width: geo.size.width, height: geo.size.height)
                }
                .padding(24)
            } else {
                ContentUnavailableView(
                    "No Preview",
                    systemImage: "number.square",
                    description: Text("Add an image to preview the counting slide.")
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }

    private func fittedSlideSize(in available: CGSize, aspect: CGFloat) -> CGSize {
        let maxWidth = available.width * 0.9
        let maxHeight = available.height * 0.9
        if maxWidth / aspect <= maxHeight {
            return CGSize(width: maxWidth, height: maxWidth / aspect)
        } else {
            return CGSize(width: maxHeight * aspect, height: maxHeight)
        }
    }

    // MARK: - Actions

    private func preloadFromPipeline() {
        guard images.isEmpty, !pipeline.extractedImages.isEmpty else { return }
        images = pipeline.extractedImages.map { MathTileItem(url: $0) }
        selectedImageID = images.first?.id
    }

    @MainActor
    private func addImages() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.allowedContentTypes = [.png, .jpeg, .gif, .bmp, .tiff, .webP, .heic]

        guard panel.runModal() == .OK else { return }
        let newItems = panel.urls.map { MathTileItem(url: $0) }
        images.append(contentsOf: newItems)
        if selectedImageID == nil {
            selectedImageID = images.first?.id
        }
    }

    private func remove(_ item: MathTileItem) {
        images.removeAll { $0.id == item.id }
        if selectedImageID == item.id {
            selectedImageID = images.first?.id
        }
    }

    private func removeAtOffsets(_ offsets: IndexSet) {
        images.remove(atOffsets: offsets)
        if let selectedImageID, !images.contains(where: { $0.id == selectedImageID }) {
            self.selectedImageID = images.first?.id
        }
    }

    @MainActor
    private func createPowerPoint() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [UTType(filenameExtension: "pptx") ?? .data]
        panel.nameFieldStringValue = "counting_game.pptx"

        guard panel.runModal() == .OK, let url = panel.url else { return }

        let items = images
        let orientation = orientation

        isExporting = true
        resultMessage = nil

        Task {
            do {
                let slides = try items.map { item in
                    CountingSlide(imageData: try Data(contentsOf: item.url), copies: item.copies)
                }
                let data = try TiledPPTXExporter.makeCountingPPTX(slides: slides, orientation: orientation)
                try data.write(to: url, options: .atomic)
                DataBusClient.send("Exported counting game PPTX: \(url.lastPathComponent)")
                resultIsError = false
                resultMessage = "Exported \(url.lastPathComponent)."
            } catch {
                resultIsError = true
                resultMessage = "Could not export: \(error.localizedDescription)"
            }
            isExporting = false
        }
    }
}

struct MathTileItem: Identifiable, Equatable {
    let id = UUID()
    let url: URL
    var copies: Int = 1
}

/// Letter slide dimensions in inches, matching `TiledPPTXExporter.slideSize(for:)`
/// (8.5in = 7,772,400 EMU, 11in = 10,058,400 EMU).
private enum CountingSlideInches {
    static let longSide: CGFloat = 11
    static let shortSide: CGFloat = 8.5

    static func size(for orientation: PowerPointSlideOrientation) -> CGSize {
        orientation == .landscape
            ? CGSize(width: longSide, height: shortSide)
            : CGSize(width: shortSide, height: longSide)
    }
}

/// Renders the counting-game grid for one slide, matching
/// `TiledPPTXExporter.countingGrid` and its 0.25in margin / 0.1in gap
/// placement math on the exporter's Letter (8.5x11in) slide exactly (scaled
/// from real inches to the preview's points), with one common aspect-fit
/// size for every copy on the slide.
private struct CountingGridPreview: View {
    let imageURL: URL
    let copies: Int
    let orientation: PowerPointSlideOrientation
    let slideSize: CGSize

    private var clampedCopies: Int { max(1, min(16, copies)) }

    private var grid: (rows: Int, cols: Int) {
        TiledPPTXExporter.countingGrid(copies: clampedCopies)
    }

    private var slideInches: CGSize {
        CountingSlideInches.size(for: orientation)
    }

    var body: some View {
        let n = clampedCopies
        let rows = grid.rows
        let cols = grid.cols
        let scale = slideSize.width / slideInches.width
        let marginPx = 0.25 * scale
        let gapPx = 0.1 * scale
        let availableW = slideSize.width - (2 * marginPx) - (CGFloat(cols - 1) * gapPx)
        let availableH = slideSize.height - (2 * marginPx) - (CGFloat(rows - 1) * gapPx)
        let cellW = availableW / CGFloat(cols)
        let cellH = availableH / CGFloat(rows)
        let fitted = fittedSize(cellWidth: cellW, cellHeight: cellH, aspect: imageAspectRatio(for: imageURL))

        ZStack(alignment: .topLeading) {
            ForEach(0..<n, id: \.self) { index in
                let row = index / cols
                let col = index % cols
                let cellLeft = marginPx + (CGFloat(col) * (cellW + gapPx))
                let cellTop = marginPx + (CGFloat(row) * (cellH + gapPx))
                let left = cellLeft + ((cellW - fitted.width) / 2)
                let top = cellTop + ((cellH - fitted.height) / 2)

                CountingTile(imageURL: imageURL)
                    .frame(width: fitted.width, height: fitted.height)
                    .offset(x: left, y: top)
            }
        }
        .frame(width: slideSize.width, height: slideSize.height, alignment: .topLeading)
    }

    private func imageAspectRatio(for url: URL) -> CGFloat {
        guard let image = NSImage(contentsOf: url), image.size.height > 0 else { return 1 }
        return image.size.width / image.size.height
    }

    /// Width-first aspect fit into (cellWidth, cellHeight), matching the
    /// exporter's `countingFrames` fit exactly.
    private func fittedSize(cellWidth: CGFloat, cellHeight: CGFloat, aspect: CGFloat) -> CGSize {
        var width = cellWidth
        var height = width / max(aspect, 0.0001)
        if height > cellHeight {
            height = cellHeight
            width = height * aspect
        }
        return CGSize(width: max(1, width), height: max(1, height))
    }
}

private struct CountingTile: View {
    let imageURL: URL

    var body: some View {
        Group {
            if let image = NSImage(contentsOf: imageURL) {
                Image(nsImage: image)
                    .resizable()
                    .scaledToFit()
            } else {
                Image(systemName: "exclamationmark.triangle")
                    .foregroundStyle(.secondary)
            }
        }
    }
}
