import Foundation

/// Which tool is currently shown in the single app window.
enum SuiteStage: Hashable {
    case hub
    case browser
    case extractor
    case tiler
    case mathTiler
}

/// Shared navigation + handoff state for the hub and its three tools.
/// `chained` distinguishes the hero "run the whole pipeline" flow (auto-advance
/// with each stage's output) from a tool opened standalone from the hub (its
/// own file pickers, no auto-advance).
@MainActor
final class PipelineState: ObservableObject {
    @Published var stage: SuiteStage = .hub
    @Published var chained = false
    @Published var exportedPPTX: URL?
    @Published var extractedImages: [URL] = []

    /// Starts the hero pipeline: Browser → Extractor → Tiler, auto-advancing.
    func startChain() {
        chained = true
        exportedPPTX = nil
        extractedImages = []
        stage = .browser
    }

    /// Opens a single tool standalone from the hub (no auto-advance).
    func openTool(_ tool: SuiteStage) {
        chained = false
        exportedPPTX = nil
        extractedImages = []
        stage = tool
    }

    /// Browser finished exporting a .pptx; hand it to the Extractor.
    func advanceToExtractor(with pptx: URL) {
        exportedPPTX = pptx
        stage = .extractor
    }

    /// Extractor finished pulling images; hand them to the Tiler.
    func advanceToTiler(with images: [URL]) {
        extractedImages = images
        stage = .tiler
    }

    /// Extractor finished pulling images; hand them to the Math Tiler instead.
    /// Math Tiler isn't a step in the Browser→Extractor→Tiler chain, so this
    /// clears `chained` to avoid showing that 3-step stepper on this detour.
    func advanceToMathTiler(with images: [URL]) {
        extractedImages = images
        chained = false
        stage = .mathTiler
    }

    /// Returns to the launcher hub and clears any in-flight handoff state.
    func backToHub() {
        chained = false
        exportedPPTX = nil
        extractedImages = []
        stage = .hub
    }
}
