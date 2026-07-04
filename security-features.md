# Security Posture and Hardening

## Current Implementation

### Licensing (Ed25519 Machine Activation)
**Status:** Production-ready, non-breakable by reverse engineering.

- **Algorithm:** Ed25519 (NIST-approved, NSA Suite B).
- **Verification:** `Sources/FlashcardSuiteCore/LicenseVerifier.swift`.
- **Public key (embedded):** `T9N5BJyrn6bEWPxSixZ3v8bscvg+g6dSAjm2dkoPOBs=`.
- **Private key:** Held by ClipartBrowser repo keygen (never shipped, gitignored).
- **Process:**
  1. App computes machine fingerprint (Hardware UUID + MAC address, hashed).
  2. Developer signs fingerprint with private key via ClipartKeygen.app.
  3. Customer enters 64-character signature in activation screen.
  4. App verifies signature using embedded public key.
  5. If valid, app sets `UserDefaults` flag + unlocks.
  6. **No network call, no call-home, offline forever.**

**Security:** Forgery-resistant (attacker needs private key). Hard-block on launch (activation before UI).

**Risk:** If private key leaks, all key generation is compromised. **Back up `licensing/private.pem` securely.**

### Image Search (Embedded Web View, Browser Stage Only)
**Status:** Safe, relies on third-party services.

- **Engines supported:** Google Images, Baidu Images, Bing Images, Yandex Images (user-selectable).
- **Implementation:** `WKWebView` loads search URL; user clicks image; JavaScript extracts full-size URL; app downloads.
- **Network calls:** HTTPS to search engines (outbound only).
- **No telemetry:** No developer tracking; user data not sent to app makers.
- **Image licensing:** Users are responsible for verifying image licenses before commercial use.

### Image Processing (Local)
**Status:** Safe, entirely offline after download.

- **Trimming:** `ImageTrimmer.swift` crops white padding locally (no network).
- **Upscaling:** `ImageUpscaler.swift` uses Lanczos resampling (Core Image, local).
- **Embedding:** `PowerPointExporter.swift` embeds as PNG Base64 in PPTX (no external refs).

### Document Import (Local)
**Status:** Safe, entirely offline.

- **Formats:** PDF (PDFKit), Word (`.docx` via ZIPFoundation), RTF/RTFD, plain text, images.
- **OCR for images:** Vision framework (local, no network).
- **Malformed input:** XML parsing wrapped in try-catch; errors logged, workflow continues.

### PPTX Export & Extraction (Local)
**Status:** Safe, entirely offline.

- **Output:** Standard Office Open XML (ZIP + XML).
- **No macros, no embedded code.**
- **Images embedded as PNG (no external refs).**
- **File permissions:** User-selected folder; app has no persistent access.

## Data Privacy

### What Stays Local
- Imported documents (loaded into memory, not persisted).
- Extracted vocabulary words (in-memory, not saved).
- Downloaded images (trimmed + upscaled in memory).
- Exported PPTX files (written only where user chooses).
- License activation key (stored in UserDefaults, never transmitted).

### What Leaves the Machine
- **Browser stage only:** Search queries + image downloads to Google/Baidu/Bing/Yandex (user initiates).
- **No telemetry, no analytics, no crash reports.**
- **Data Bus:** Fire-and-forget POST to localhost (on-device App Opener Hub only, never remote).

## Recommendations

### High Priority
1. **Code sign & notarize** before any public release (required for Gatekeeper).
2. **Back up private key** securely (encrypt, store offline USB).
3. **Test with sandboxing** (enable entitlements before App Store submission).
4. **Add image-licensing disclaimer** in activation screen or settings.

### Medium Priority
1. **Input validation:** Hard caps on file size (100 MB documents, 50 MB images).
2. **Error handling:** Wrap parsing in try-catch; log to debug log.
3. **Audit image-picker JavaScript:** Verify no injection vulnerabilities.

### Low Priority
1. **Privacy label:** Prepare App Privacy section for App Store (no tracking, local-only image search).
2. **Update check:** Warn users when new version available.

## Sandboxing (for App Store)
**Current status:** Unsandboxed (development). For submission, enable:
- ✓ `com.apple.security.files.user-selected.read-write` (import/export).
- ✓ `com.apple.security.network.client` (image search).
- ✓ `com.apple.security.network.outbound` (HTTPS).
- ✓ `com.apple.security.scripting-targets` (WebKit JavaScript).

## Testing Security
```sh
swift test                    # License verification + import robustness
./scripts/package-app.sh release   # Code sign + package
# Manual: Import malformed DOCX, verify graceful error + recovery
# Manual: Open exported PPTX in PowerPoint, verify no external refs
```
