# Restart Guide — Current State

## What This Is
Flashcard Creator Suite is a native macOS app that merges three tools into one window with a launcher hub and a chained pipeline:

1. **Image Browser** → import document → extract vocabulary → pick images → export flashcard `.pptx`.
2. **PPT Image Extractor** → import `.pptx` → extract embedded images to a folder.
3. **PPT Image Tiler** → import images → create tiled `.pptx` (N copies in near-square grid).

Chain: browser export auto-flows to extractor → extractor output auto-flows to tiler → tiler export + return to hub.

## Tech Stack
- **Language:** Swift 6 / SwiftUI.
- **Platform:** macOS 14+ (Apple Silicon).
- **Build system:** Swift Package Manager.
- **Dependency:** ZIPFoundation (PPTX/DOCX).
- **License:** Good Gary Apps License Server activation (LicenseClient + SuiteLicense).
- **Data Bus:** Fire-and-forget POST to http://127.0.0.1:9800/apps/Flashcard Creator Suite/send.

## Build & Test Commands
```sh
swift test                              # Core + license tests
swift build                             # All targets (app, core)
./scripts/package-app.sh release        # Build macOS .app → DIST/Flashcard Creator Suite.app
```

## Project Structure
```
Sources/
  FlashcardCreatorSuite/         # UI layer (macOS app)
    SuiteApp.swift               # @main, window setup
    AppShell.swift               # Main window container
    HubView.swift                # Launcher hub (pipeline card + tool cards)
    PipelineState.swift          # Navigation + file handoff state machine
    BrowserView.swift            # Import → vocabulary → image search → export
    ExtractorView.swift          # PPT input → extract images → folder output
    TilerView.swift              # Image folder input → tile grid → tiled PPT
    Licensing/
      LicenseClient.swift        # Server API client + key validation
      SuiteLicense.swift         # Certificate check-in + offline grace period
  FlashcardSuiteCore/            # Logic layer (testable)
    VocabularyExtractor.swift    # Parse "Vocabulary" / "Key Words" sections
    PPTXImageExtractor.swift     # Extract images from .pptx
    TiledPPTXExporter.swift      # Create tiled .pptx with live preview
    PowerPointExporter.swift     # PPTX generation (all stages)
    ImageSearch*.swift           # Web view + picker for clipart
    ImageTrimmer.swift           # White-padding removal
    ImageUpscaler.swift          # Lanczos upscaling
Tests/
  FlashcardSuiteTests/           # Unit + integration tests
scripts/
  package-app.sh                 # Build → .app bundle
```

## Current Version & Releases
- **Version:** 0.1.0 (initial).
- **Build:** `swift build` locally → `DIST/Flashcard Creator Suite.app` via `scripts/package-app.sh release`.
- **No public releases yet** (development stage).

## How to Resume a Session
1. **Read context:** `claude.md` + `memory.md` (2 min).
2. **Check state:** `swift test` (unit tests pass?), `swift build` (compiles?).
3. **Verify packaging:** `./scripts/package-app.sh release` → test the `.app`.
4. **End-to-end flow:** Launch app → enter hub → browser stage → export PPT → extractor auto-opens → export images → tiler auto-opens → export tiled PPT → back to hub.

## Licensing (License Key Server)
- **Activation flow:** User pastes a purchased `GGA-` prefixed license key at launch → `LicenseClient.swift` validates against https://license.goodgaryapps.com → Server returns an Ed25519-signed short-lived certificate → Background check-in renews the certificate.
- **Offline grace period:** Certificate validity covers offline operation; if renewal fails, the app grants a grace period before requiring reconnection.
- **Revocation:** Server stops issuing renewals; certificate expires and blocks further offline use.
- **Deactivation:** User selects "Deactivate This Device" in License menu → clears local certificate → requires new license key to reactivate.
- **Product code:** `flashcard_creator_suite_mac`.
- **Implementation:** `Sources/FlashcardCreatorSuite/Licensing/LicenseClient.swift` + `SuiteLicense.swift`.

## Data Bus Integration
Fire-and-forget on export completion (browser export, extractor output, tiler output):
```swift
import Foundation
let databus = DataBus("Flashcard Creator Suite")
databus.send("Exported flashcard deck: \(filename)")
```

## Troubleshooting
- **Tests fail:** Check `Sources/FlashcardSuiteCore/` for logic errors. Add test cases before fixing.
- **App won't package:** Verify `scripts/package-app.sh` can find Swift binary. Check `package-app.sh` for permissions.
- **License won't activate:** Check server reachability (https://license.goodgaryapps.com/health), error code shown in activation dialog, and that the `GGA-` key is for product `flashcard_creator_suite_mac`.
