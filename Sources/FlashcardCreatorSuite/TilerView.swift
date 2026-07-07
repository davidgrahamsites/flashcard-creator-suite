import AppKit
import FlashcardSuiteCore
import SwiftUI
import UniformTypeIdentifiers

/// Loads a set of images, tiles N copies of each onto its own slide, and
/// exports a print-ready .pptx. Left column: controls + image list. Right:
/// a live preview of the selected slide's tile grid.
struct TilerView: View {
    @EnvironmentObject private var pipeline: PipelineState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var images: [TilerImageItem] = []
    @State private var selectedImageID: UUID?
    @State private var tilesPerSlide = 4
    @State private var orientation: PowerPointSlideOrientation = .portrait
    @State private var isExporting = false
    @State private var resultMessage: String?
    @State private var resultIsError = false

    private var selectedImage: TilerImageItem? {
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
                Text("PPT Image Tiler")
                    .font(.title2.bold())
                Text("Tile copies of each image onto print-ready slides.")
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
                ContentUnavailableView("No Images", systemImage: "photo.stack", description: Text("Add images to tile."))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List(selection: $selectedImageID) {
                    ForEach(images) { item in
                        HStack(spacing: 8) {
                            thumbnail(for: item)
                                .frame(width: 36, height: 36)
                                .clipShape(RoundedRectangle(cornerRadius: 4))
                            Text(item.url.lastPathComponent)
                                .lineLimit(1)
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
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Tiles per slide")
                Spacer()
                Stepper(value: $tilesPerSlide, in: 1...30) {
                    EmptyView()
                }
                .labelsHidden()
                TextField("Tiles", value: $tilesPerSlide, format: .number)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 50)
                    .onChange(of: tilesPerSlide) { _, newValue in
                        tilesPerSlide = min(30, max(1, newValue))
                    }
            }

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

    private func thumbnail(for item: TilerImageItem) -> some View {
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
                    let aspect: CGFloat = orientation == .landscape ? 4.0 / 3.0 : 3.0 / 4.0
                    let slideSize = fittedSlideSize(in: geo.size, aspect: aspect)

                    ZStack {
                        RoundedRectangle(cornerRadius: 6)
                            .fill(.white)
                            .frame(width: slideSize.width, height: slideSize.height)
                            .shadow(radius: 6)

                        TileGridPreview(
                            imageURL: selectedImage.url,
                            tiles: tilesPerSlide,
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
                    systemImage: "square.grid.3x3",
                    description: Text("Add an image to preview the tiled slide.")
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
        images = pipeline.extractedImages.map { TilerImageItem(url: $0) }
        selectedImageID = images.first?.id
    }

    @MainActor
    private func addImages() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.allowedContentTypes = [.png, .jpeg, .gif, .bmp, .tiff, .webP, .heic]

        guard panel.runModal() == .OK else { return }
        let newItems = panel.urls.map { TilerImageItem(url: $0) }
        images.append(contentsOf: newItems)
        if selectedImageID == nil {
            selectedImageID = images.first?.id
        }
    }

    private func remove(_ item: TilerImageItem) {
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
        panel.nameFieldStringValue = "tiled_flashcards.pptx"

        guard panel.runModal() == .OK, let url = panel.url else { return }

        let urls = images.map(\.url)
        let tiles = tilesPerSlide
        let orientation = orientation

        isExporting = true
        resultMessage = nil

        Task {
            do {
                let imageData = try urls.map { try Data(contentsOf: $0) }
                let data = try TiledPPTXExporter.makeTiledPPTX(
                    images: imageData,
                    tilesPerSlide: tiles,
                    orientation: orientation
                )
                try data.write(to: url, options: .atomic)
                DataBusClient.send("Exported tiled PPTX: \(url.lastPathComponent)")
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

struct TilerImageItem: Identifiable, Equatable {
    let id = UUID()
    let url: URL
}

/// Renders the grid of tiled copies for one slide, matching
/// `TiledPPTXExporter.computeGrid` with proportional 0.2in-equivalent padding.
private struct TileGridPreview: View {
    let imageURL: URL
    let tiles: Int
    let slideSize: CGSize

    private var grid: (rows: Int, cols: Int) {
        TiledPPTXExporter.computeGrid(tiles: max(1, min(30, tiles)))
    }

    var body: some View {
        let tileCount = max(1, min(30, tiles))
        let rows = grid.rows
        let cols = grid.cols
        // 0.2in padding against an 8.5x11in slide, expressed as a fraction of
        // the shorter slide dimension so it scales proportionally with the preview.
        let padFraction: CGFloat = 0.2 / 8.5
        let padding = min(slideSize.width, slideSize.height) * padFraction

        VStack(spacing: padding) {
            ForEach(0..<rows, id: \.self) { row in
                HStack(spacing: padding) {
                    ForEach(0..<cols, id: \.self) { col in
                        let index = row * cols + col
                        if index < tileCount {
                            TileCell(imageURL: imageURL)
                        } else {
                            Color.clear
                        }
                    }
                }
            }
        }
        .padding(padding)
    }
}

private struct TileCell: View {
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
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.gray.opacity(0.08))
    }
}
