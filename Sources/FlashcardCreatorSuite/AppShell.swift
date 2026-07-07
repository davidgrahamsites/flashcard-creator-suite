import SwiftUI

/// Owns pipeline navigation state and switches between the hub and the three
/// tools. Shows a compact top bar with a back-to-hub button and, while running
/// the chained pipeline, a 3-step stepper.
struct AppShell: View {
    @StateObject private var pipeline = PipelineState()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 0) {
            if pipeline.stage != .hub {
                topBar
                Divider()
            }

            Group {
                switch pipeline.stage {
                case .hub:
                    HubView()
                        .environmentObject(pipeline)
                case .browser:
                    ContentView(onExportedPPTX: { url in
                        DataBusClient.send("Exported flashcard PPTX: \(url.lastPathComponent)")
                        if pipeline.chained {
                            pipeline.advanceToExtractor(with: url)
                        }
                    })
                    .environmentObject(pipeline)
                case .extractor:
                    ExtractorView()
                        .environmentObject(pipeline)
                case .tiler:
                    TilerView()
                        .environmentObject(pipeline)
                case .mathTiler:
                    MathTilerView()
                        .environmentObject(pipeline)
                }
            }
            .transition(.opacity)
            .animation(Motion.easeOut(0.2, reduced: reduceMotion), value: pipeline.stage)
        }
    }

    private var topBar: some View {
        HStack(spacing: 16) {
            Button {
                pipeline.backToHub()
            } label: {
                Label("Hub", systemImage: "house.fill")
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(.quaternary, in: Capsule())

            if pipeline.chained {
                Spacer()
                PipelineStepper(currentStage: pipeline.stage)
                Spacer()
            } else {
                Spacer()
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(.bar)
    }
}

/// Browser → Extract → Tile step indicator for the chained pipeline.
private struct PipelineStepper: View {
    let currentStage: SuiteStage
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let steps: [(stage: SuiteStage, label: String, icon: String)] = [
        (.browser, "Browser", "photo.on.rectangle.angled"),
        (.extractor, "Extract", "square.stack.3d.up"),
        (.tiler, "Tile", "square.grid.3x3")
    ]

    private var currentIndex: Int {
        steps.firstIndex { $0.stage == currentStage } ?? 0
    }

    var body: some View {
        HStack(spacing: 8) {
            ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                stepView(index: index, step: step)
                if index < steps.count - 1 {
                    Image(systemName: "chevron.right")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
            }
        }
    }

    @ViewBuilder
    private func stepView(index: Int, step: (stage: SuiteStage, label: String, icon: String)) -> some View {
        let isCurrent = index == currentIndex
        let isCompleted = index < currentIndex

        HStack(spacing: 5) {
            Image(systemName: isCompleted ? "checkmark.circle.fill" : step.icon)
                .foregroundStyle(isCompleted ? .green : (isCurrent ? Color.accentColor : .secondary))
            Text(step.label)
                .foregroundStyle(isCurrent ? .primary : .secondary)
                .fontWeight(isCurrent ? .semibold : .regular)
        }
        .font(.callout)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background {
            if isCurrent {
                Capsule().fill(Color.accentColor.opacity(0.15))
            }
        }
        .animation(Motion.easeOut(0.2, reduced: reduceMotion), value: isCurrent)
    }
}
