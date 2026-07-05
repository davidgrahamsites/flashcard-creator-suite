# Security Posture and Hardening

## Current Implementation

### Licensing (Good Gary Apps License Server Activation)
**Status:** Production-ready. Server-issued, short-lived signed certificates instead of an offline machine-locked key.

- **Server:** `https://license.goodgaryapps.com` (HTTPS only, no plaintext fallback).
- **Product code:** `flashcard_creator_suite_mac`.
- **Client:** `Sources/FlashcardCreatorSuite/Licensing/LicenseClient.swift` (single-file, dependency-free copy of the reference client; see file header for the one local deviation — `activate()` also returns `machinesUsed`/`machineQuota` for the "device N of Q" UI).
- **App wrapper:** `Sources/FlashcardCreatorSuite/Licensing/SuiteLicense.swift` binds the client to the product config above.
- **Algorithm:** Ed25519 (server signs a short-lived certificate; app verifies locally with the embedded public key `MCowBQYDK2VwAyEA8TR62muVILf9TRKDSvkebAzmPvU55qEQ7xjPQ5xAhq8=`).
- **Process:**
  1. Customer enters their license key in the activation screen (no email field, no fingerprint shown to the user).
  2. App fingerprints the device locally (UUID + IOPlatformUUID, SHA-256, never displayed) and calls `POST /api/v1/activate`.
  3. Server returns a signed certificate; the app verifies it locally and stores it (0600 permissions) in Application Support.
  4. On each launch, the app silently calls `checkInIfNeeded()` in the background — it only contacts the server once the certificate's check-in window has passed, and never blocks the UI.
  5. **Offline grace:** if the server is unreachable at check-in time, the app fails open and keeps working until the certificate's `expires_at` (set by the server's policy grace period).
  6. **Revocation:** a license stops working by the server not renewing the certificate at the next check-in (revoked/refunded/suspended/canceled all return a terminal error that locks the app on next contact) — there is no local "kill switch," it's enforced server-side.
  7. No machine fingerprint or raw key is ever shown to the user; the License window (see below) only shows a masked key (`GGA-XXXX…last4`).

**Security:** Forgery-resistant (attacker needs the server's Ed25519 private key, held only by the License Key Server). HTTPS only. Hard-block on launch (activation before UI) with fail-open grace so a transient outage never locks out an already-activated customer.

**License management:** App menu → License… opens a small window showing status, masked key, and a "Deactivate This Device" button (frees a device slot on the customer's license).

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
- License certificate (stored in Application Support, 0600 permissions; only the masked key is shown to the user).

### What Leaves the Machine
- **Browser stage only:** Search queries + image downloads to Google/Baidu/Bing/Yandex (user initiates).
- **Licensing:** Activation, periodic check-in, and deactivation calls to `license.goodgaryapps.com` (HTTPS).
- **No telemetry, no analytics, no crash reports.**
- **Data Bus:** Fire-and-forget POST to localhost (on-device App Opener Hub only, never remote).

## Recommendations

### High Priority
1. **Code sign & notarize** before any public release (required for Gatekeeper).
2. **Test with sandboxing** (enable entitlements before App Store submission).
3. **Add image-licensing disclaimer** in activation screen or settings.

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
swift test                    # Import/export/vocabulary robustness
./scripts/package-app.sh release   # Code sign + package
# Manual: Activate/deactivate a real license against license.goodgaryapps.com
# Manual: Import malformed DOCX, verify graceful error + recovery
# Manual: Open exported PPTX in PowerPoint, verify no external refs
```
