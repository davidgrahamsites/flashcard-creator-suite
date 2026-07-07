import SwiftUI

/// The launcher landing page: a hero card that kicks off the full chained
/// pipeline, plus three standalone tool cards.
struct HubView: View {
    @EnvironmentObject private var pipeline: PipelineState

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                header
                HeroCard { pipeline.startChain() }
                    .frame(maxWidth: 720)

                LazyVGrid(columns: [GridItem(.flexible(), spacing: 18), GridItem(.flexible(), spacing: 18)], spacing: 18) {
                    ToolCard(
                        icon: "photo.on.rectangle.angled",
                        title: "Image Browser",
                        subtitle: "Import a document, search images, and build a flashcard deck.",
                        action: { pipeline.openTool(.browser) }
                    )
                    ToolCard(
                        icon: "square.stack.3d.up",
                        title: "PPT Image Extractor",
                        subtitle: "Pull every embedded picture out of a .pptx into a folder.",
                        action: { pipeline.openTool(.extractor) }
                    )
                    ToolCard(
                        icon: "square.grid.3x3",
                        title: "PPT Image Tiler",
                        subtitle: "Tile copies of each image onto print-ready slides.",
                        action: { pipeline.openTool(.tiler) }
                    )
                    ToolCard(
                        icon: "number.square",
                        title: "Math Game Tiler",
                        subtitle: "Counting-game slides: N copies of each picture.",
                        action: { pipeline.openTool(.mathTiler) }
                    )
                }
                .frame(maxWidth: 900)
            }
            .padding(28)
            .frame(maxWidth: .infinity)
        }
        .background(.background)
    }

    private var header: some View {
        VStack(spacing: 6) {
            Text("Flashcard Creator Suite")
                .font(.system(size: 34, weight: .bold, design: .rounded))
            Text("Build vocabulary flashcards and print-ready tiled decks, start to finish.")
                .font(.title3)
                .foregroundStyle(.secondary)
        }
        .multilineTextAlignment(.center)
    }
}

private struct HeroCard: View {
    let action: () -> Void
    @State private var isHovering = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button(action: action) {
            HStack(spacing: 20) {
                ZStack {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [Color.accentColor, Color.accentColor.opacity(0.55)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 64, height: 64)
                    Image(systemName: "wand.and.stars")
                        .font(.system(size: 26, weight: .semibold))
                        .foregroundStyle(.white)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text("Create Flashcards")
                        .font(.title2.bold())
                    Text("Pick images → flashcard deck → print-ready tiles")
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Image(systemName: "arrow.forward.circle.fill")
                    .font(.system(size: 30))
                    .foregroundStyle(Color.accentColor)
            }
            .padding(22)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18))
            .overlay(
                RoundedRectangle(cornerRadius: 18)
                    .stroke(
                        LinearGradient(
                            colors: [Color.accentColor.opacity(0.6), Color.accentColor.opacity(0.1)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1.5
                    )
            )
            .shadow(color: .black.opacity(isHovering ? 0.18 : 0.08), radius: isHovering ? 16 : 8, y: isHovering ? 8 : 4)
            .scaleEffect(isHovering ? 1.015 : 1.0)
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(Motion.easeOut(0.15, reduced: reduceMotion)) {
                isHovering = hovering
            }
        }
    }
}

private struct ToolCard: View {
    let icon: String
    let title: String
    let subtitle: String
    let action: () -> Void
    @State private var isHovering = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 12) {
                Image(systemName: icon)
                    .font(.system(size: 26, weight: .medium))
                    .foregroundStyle(Color.accentColor)
                    .frame(width: 44, height: 44)
                    .background(Color.accentColor.opacity(0.12), in: RoundedRectangle(cornerRadius: 10))

                Text(title)
                    .font(.headline)

                Text(subtitle)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, minHeight: 150, alignment: .topLeading)
            .padding(18)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14))
            .overlay(
                RoundedRectangle(cornerRadius: 14)
                    .stroke(Color(.quaternaryLabelColor), lineWidth: 1)
            )
            .shadow(color: .black.opacity(isHovering ? 0.14 : 0.05), radius: isHovering ? 10 : 4, y: isHovering ? 5 : 2)
            .scaleEffect(isHovering ? 1.02 : 1.0)
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(Motion.easeOut(0.15, reduced: reduceMotion)) {
                isHovering = hovering
            }
        }
    }
}

#Preview {
    HubView()
        .environmentObject(PipelineState())
        .frame(width: 1000, height: 720)
}
