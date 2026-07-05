# Memory

## Durable Decisions
- **Native Swift/SwiftUI macOS app** (no Electron, no web wrapper).
- **One window, one stage at a time**, with a launcher hub and stage navigation.
- **Real file handoff between stages** (exported PPT flows to extractor, extracted images flow to tiler).
- **Pure Swift port** of three separate tools (ClipartBrowser image-picking flow + PPTXImageExtractor + TiledPPTXExporter) merged into one cohesive pipeline.
- **License Key Server activation** (resolved 2026-07-05): User pastes purchased `GGA-` license key at launch → server validates & returns Ed25519-signed certificate → background renewal + offline grace period; deactivation clears certificate. Seam replaced offline gate (LicenseProviding protocol deleted).
- **Data Bus integration** (fire-and-forget, localhost-only) to signal completion events to App Opener Hub.

## Origins
- **Browser stage** adapted from ClipartBrowser (vocabulary extraction, image search, flashcard PPTX export).
- **Extractor stage** ported from `/Users/appleadmin/Python/extractimage` (PPT image extraction).
- **Tiler stage** ported from `/Users/appleadmin/Apps/PPT Image Tiler` (image tiling in near-square grid).
- **Math Tiler tool** ported from `/Users/appleadmin/Apps/Math Game Picture Tiler` (Python/PyQt6), ported 2026-07-05. The original had no live preview at all — one image per slide, per-image "Copies" spinbox (1–16), preset near-square grid, 0.25in margin / 0.1in gap. This port's whole point is a live preview using the exact placement math.
- **All source projects left untouched** in their original locations (not merged into this repo).

## Known Requirements
- Hub view must show pipeline overview and allow entry into each tool standalone.
- Browser stage: import document (PDF/DOCX/images) → extract vocabulary (with user review/edit) → search images per word → review flashcards → export portrait/landscape PPTX with optional word labels.
- Extractor stage: open any `.pptx` → extract embedded images to user-chosen folder (slide001_img01.png naming).
- Tiler stage: open folder of images → create `.pptx` with each image tiled N times (1–30 tiles, 0.2in padding) in near-square grid, portrait/landscape orientation, with live preview pane.
- Math Tiler tool (hub-only, not chained): add images → per-image Copies (1–16) → one slide per image with preset grid (1→(1,1) … 13-16→(4,4), else sqrt grid), 0.25in margin / 0.1in gap, live preview.
- Chained flow: browser export auto-opens extractor input panel; extractor output auto-opens tiler input panel; tiler completion can return to hub.
- License check on launch (hard block, offline verification).
- No network calls except image search in browser stage (user selects search engine).
- No analytics, no telemetry.
- No persistent user data except license activation key (stored in UserDefaults).

## Constraints
- Minimum macOS 14 (Sonoma).
- ZIPFoundation as sole dependency (PPTX/DOCX handling).
- App builds to a single self-contained `.app` via `scripts/package-app.sh`.
