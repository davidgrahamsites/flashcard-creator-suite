# UI Design Overview

## Navigation Flow
The app follows a **hub-and-spoke pipeline** model:

1. **Hub** (launcher) — Pipeline overview + four standalone tool cards.
2. **Browser** — Import document → review words → search images → export flashcard PPT.
3. **Extractor** — Import PPT → extract images → pick output folder.
4. **Tiler** — Import image folder → set tile grid + orientation → live preview → export tiled PPT.
5. **Math Tiler** (standalone only, not part of the chain) — Add images, set a per-image "Copies" count (1–16), live preview of each image's counting-game slide → export tiled PPT.

**Chained flow:** Browser export → Extractor auto-opens → Extractor output → Tiler auto-opens → Tiler result + back to hub.

## Views (Actual SwiftUI Structure)

### Root: `SuiteApp.swift`
- `@main` entry point.
- Handles license check before main window (hard block on launch).
- Opens main app window if licensed.

### Main Window: `AppShell.swift`
- `NSWindow` container managed by SwiftUI.
- Holds the active stage (hub, browser, extractor, or tiler).
- Minimum size: 980 × 680.
- Title bar: Shows app name + current stage.

### Hub View: `HubView.swift` (Launcher)
- **Hero card:** Pipeline overview (visual step indicator: 1→2→3 with arrows).
- **Tool cards** (2×2 grid):
  1. Browser card (import icon, description, "Open" button).
  2. Extractor card (extract icon, description, "Open" button).
  3. Tiler card (tile icon, description, "Open" button).
  4. Math Tiler card (`number.square` icon, description, "Open" button) — standalone only, not part of the chained pipeline.
- **Back navigation:** Grayed out on hub (no parent).
- Clean macOS aesthetic, light/dark mode support.

### Browser Stage: `BrowserView.swift`
- **Sub-stages** (vertical stepper):
  1. Import (file picker + drag-and-drop zone).
  2. Review Words (editable list, add/delete/reorder).
  3. Image Search (tabbed browser, one tab per word).
  4. Flashcard Preview (live card rendering, settings panel).
- **Export button** (bottom right) → PPT save dialog.
- **Back button** (top left) → hub.
- Auto-advances extractor input on PPT export.

### Extractor Stage: `ExtractorView.swift`
- **Input:** PPT file picker (button + drag-and-drop).
- **Output:** Folder picker (button).
- **Progress:** Extraction status (count of extracted images).
- **Export button** → extracts images, copies to user's folder.
- **Back button** → hub (or previous stage in chain).
- Auto-advances tiler input on completion.

### Tiler Stage: `TilerView.swift`
- **Input:** Image folder picker.
- **Controls:** Tile count (1–30), orientation (portrait/landscape), padding.
- **Preview pane:** Live grid preview (updates as settings change).
- **Export button** → tiled PPT save dialog.
- **Back button** → hub or previous stage.

### Math Tiler Tool: `MathTilerView.swift` (standalone, hub only)
- **Input:** Add Images… multi-select; each row shows thumbnail + filename + per-image "Copies" stepper/text field (1–16).
- **Controls:** Orientation (portrait/landscape segmented picker).
- **Preview pane:** Live counting-game slide for the selected (or first) image, using the exact `TiledPPTXExporter.countingGrid`/margin/gap placement math — updates on Copies change, orientation change, and selection change.
- **Export button** → `TiledPPTXExporter.makeCountingPPTX` save dialog (default `counting_game.pptx`).
- Not wired into the chained pipeline; opened only from its hub card.

## Layout Details

### Window Sizing
- Main: **980 × 680 minimum**.
- Resizable; all views adapt to available width.

### Typography & Color
- **Fonts:** System SF Pro (UI), SF Mono (technical info).
- **Colors:** macOS system colors (light/dark mode aware).
- **Spacing:** 12 px default padding, 6 px inter-element gaps.

### Accessibility
- All buttons have text labels.
- Drag handles visible for reordering.
- Text selection enabled for copy-paste (machine ID, etc.).
- Checkerboard background for transparency (image trimming preview).

## State Management
- **Activation state:** Idle → Activating → Success/Error state machine; user pastes purchased `GGA-` license key; License window (Menu → License) shows masked key + Deactivate This Device button; offline grace period tracked by SuiteLicense.
- **Pipeline state:** `PipelineState` (@StateObject, tracks stage + file handoff).
- **Stage state:** Each view holds its own @State (document, words, images, settings).
- No persistence beyond license key (no saved project files).

## Interactions

### Drag-and-Drop
- **Hub:** (none).
- **Browser, Extractor:** Drop documents/images/folders anywhere in stage view.
- **Tiler:** Drop images or folders.

### File Handoff
- Browser export → Extractor auto-opens input file picker (pre-populated with PPT path).
- Extractor export → Tiler auto-opens folder picker (pre-populated with extraction folder).
- Tiler result → Back to hub.

### Keyboard Shortcuts
- **Cmd+S:** Save (if export button is active, triggers save dialog).
- **Return:** Submit text fields, advance.
- **Cmd+,:** Preferences (reserved, not implemented yet).

## Visual Polish
- **Light/Dark mode:** Native via `@Environment(\.colorScheme)`.
- **App icon:** Placeholder (candidate for custom branding).
- **Fonts:** System SF fonts only.
- **No external assets:** All UI built with SwiftUI primitives.
