import AppKit
import FlashcardSuiteCore
import SwiftUI
import UniformTypeIdentifiers

/// Extracts every embedded picture from a .pptx into a folder. Preloads the
/// input .pptx from the pipeline when arriving chained from the Browser;
/// otherwise the user picks one.
struct ExtractorView: View {
    @EnvironmentObject private var pipeline: PipelineState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var inputPPTX: URL?
    @State private var outputFolder: URL?
    @State private var logLines: [String] = []
    @State private var extractedURLs: [URL] = []
    @State private var isExtracting = false
    @State private var errorMessage: String?

    private var canExtract: Bool {
        inputPPTX != nil && outputFolder != nil && !isExtracting
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            header

            GroupBox("Input") {
                HStack {
                    Image(systemName: "doc.richtext")
                        .foregroundStyle(.secondary)
                    Text(inputPPTX?.lastPathComponent ?? "No .pptx selected")
                        .lineLimit(1)
                        .foregroundStyle(inputPPTX == nil ? .secondary : .primary)
                    Spacer()
                    Button("Choose .pptx…", action: choosePPTX)
                        .disabled(isExtracting)
                }
                .padding(8)
            }

            GroupBox("Output Folder") {
                HStack {
                    Image(systemName: "folder")
                        .foregroundStyle(.secondary)
                    Text(outputFolder?.path ?? "No folder selected")
                        .lineLimit(1)
                        .foregroundStyle(outputFolder == nil ? .secondary : .primary)
                    Spacer()
                    Button("Choose Folder…", action: chooseOutputFolder)
                        .disabled(isExtracting)
                }
                .padding(8)
            }

            HStack {
                Button {
                    extract()
                } label: {
                    if isExtracting {
                        ProgressView().controlSize(.small)
                    }
                    Text("Extract Images")
                }
                .buttonStyle(.borderedProminent)
                .disabled(!canExtract)

                if let errorMessage {
                    Text(errorMessage)
                        .foregroundStyle(.red)
                        .font(.callout)
                        .transition(.opacity)
                }

                Spacer()

                if !extractedURLs.isEmpty {
                    Text("\(extractedURLs.count) image\(extractedURLs.count == 1 ? "" : "s") extracted")
                        .foregroundStyle(.secondary)
                        .transition(.opacity)
                }
            }
            .animation(Motion.easeOut(0.2, reduced: reduceMotion), value: errorMessage)
            .animation(Motion.easeOut(0.2, reduced: reduceMotion), value: extractedURLs.isEmpty)

            GroupBox("Log") {
                ScrollView {
                    VStack(alignment: .leading, spacing: 2) {
                        ForEach(Array(logLines.enumerated()), id: \.offset) { _, line in
                            Text(line)
                                .font(.system(.caption, design: .monospaced))
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(8)
                }
                .frame(minHeight: 160)
            }

            if !extractedURLs.isEmpty {
                resultActions
                    .transition(.opacity)
            }

            Spacer()
        }
        .animation(Motion.easeOut(0.2, reduced: reduceMotion), value: extractedURLs.isEmpty)
        .padding(20)
        .onAppear(perform: preloadFromPipeline)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("PPT Image Extractor")
                .font(.title2.bold())
            Text("Pull every embedded picture out of a .pptx into a folder.")
                .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private var resultActions: some View {
        HStack {
            if pipeline.chained {
                Button {
                    pipeline.advanceToTiler(with: extractedURLs)
                } label: {
                    Label("Continue to Tiler", systemImage: "arrow.forward")
                }
                .buttonStyle(.borderedProminent)

                Button {
                    pipeline.advanceToMathTiler(with: extractedURLs)
                } label: {
                    Label("Continue to Math Tiler", systemImage: "number.square")
                }
            } else {
                Button("Send to Tiler") {
                    pipeline.extractedImages = extractedURLs
                    pipeline.stage = .tiler
                }
                Button("Send to Math Tiler") {
                    pipeline.advanceToMathTiler(with: extractedURLs)
                }
                Button("Reveal in Finder") {
                    if let outputFolder {
                        NSWorkspace.shared.activateFileViewerSelecting([outputFolder])
                    }
                }
            }
        }
    }

    private func preloadFromPipeline() {
        if inputPPTX == nil, let pptx = pipeline.exportedPPTX {
            inputPPTX = pptx
        }
    }

    @MainActor
    private func choosePPTX() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.allowedContentTypes = [UTType(filenameExtension: "pptx") ?? .data]

        guard panel.runModal() == .OK, let url = panel.url else { return }
        inputPPTX = url
        extractedURLs = []
        logLines = []
        errorMessage = nil
    }

    @MainActor
    private func chooseOutputFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false

        guard panel.runModal() == .OK, let url = panel.url else { return }
        outputFolder = url
    }

    @MainActor
    private func extract() {
        guard let inputPPTX, let outputFolder else { return }

        isExtracting = true
        errorMessage = nil
        logLines = []
        extractedURLs = []

        Task.detached {
            do {
                let urls = try PPTXImageExtractor.extractImages(from: inputPPTX, to: outputFolder) { line in
                    Task { @MainActor in
                        logLines.append(line)
                    }
                }
                await MainActor.run {
                    extractedURLs = urls
                    isExtracting = false
                }
            } catch {
                await MainActor.run {
                    errorMessage = error.localizedDescription
                    isExtracting = false
                }
            }
        }
    }
}
