# Deployment Plan

## Build Target
macOS 14 (Sonoma) and newer; M1 and Intel Macs.

## Local Build Process
```bash
swift test                                    # Run unit tests
./scripts/package-app.sh release              # Package app → DIST/"Flashcard Creator Suite.app"
```

Build output:
- **Flashcard Creator Suite.app** — customer-facing macOS app (single launcher with three tools).

## Code Signing and Notarization
**Status:** Currently unsigned and unnotarized (fine for direct distribution today).

### Steps to Enable (before App Store submission)
1. **Obtain Developer ID:**
   - Apple Developer Program ($99/year).
   - Generate Developer ID Certificate in Xcode.
   - Export as `.p12` (keep private).

2. **Update build scripts:**
   - `scripts/package-app.sh`: Add `--sign "Developer ID Application: Your Name"` to codesign step.

3. **Notarize for Gatekeeper:**
   ```bash
   xcrun notarytool submit "Flashcard Creator Suite.app.zip" --apple-id <email> --password <token> --team-id <id>
   xcrun stapler staple "Flashcard Creator Suite.app"
   ```

## Distribution Channels

### Option A: Direct Download (Current)
- **Host:** GitHub Releases (tag `vX.Y.Z`).
- **Format:** `.zip` containing `.app`.
- **Status:** Unsigned. Users see Gatekeeper warning; first launch requires dismissal.
- **Recommended before 1.0:** Enable code signing + notarization (above).

### Option B: Mac App Store (Future)
- **Bundle ID:** `com.flashcardcreatorsuite.app` (must be registered in App Store Connect).
- **Sandbox entitlements:** User-selected file I/O, network client (web image search), clipboard.
- **Review risk:** Guideline 5.2.2 (third-party image search). Mitigate via in-app disclaimer and user-control language.
- **Status:** Not yet submitted. Requires signing, notarization, privacy label.

## License Key Distribution
- **System:** Ed25519 machine-lock (same as ClipartBrowser).
- **Keygen:** Use existing `ClipartBrowser/ClipartKeygen.app` or build from ClipartBrowser sources.
- **Workflow:**
  1. Customer provides Machine ID from Flashcard Creator Suite activation screen.
  2. Developer runs Keygen, signs Machine ID with private key, returns 64-char signature.
  3. Customer pastes signature; app verifies (no network call).

## Release Workflow
1. Bump version in `Package.swift`.
2. Run `swift test`.
3. Commit and tag: `git tag -a vX.Y.Z && git push origin vX.Y.Z`.
4. Build locally: `./scripts/package-app.sh release`.
5. Zip: `cd DIST && zip -r "Flashcard Creator Suite-vX.Y.Z.zip" "Flashcard Creator Suite.app"`.
6. Upload to GitHub Release.

## Testing Before Release
1. **Unit tests:** `swift test` (document import, vocabulary extraction, PPTX export, tiling logic).
2. **Integration:** Package `.app`, test full workflow on clean Mac (import → image search → export → extract → tile).
3. **Licensing:** Generate key with Keygen, activate on fresh machine fingerprint, verify unlock.
4. **Export verification:** Open PowerPoint in Keynote, PowerPoint, Google Slides; verify layout, images, labels.

## Current Gaps Before 1.0
- [ ] Code signing with Developer ID.
- [ ] Notarization workflow (requires App-Specific Password).
- [ ] Custom app icon (replace system placeholder).
- [ ] App Store bundle ID registration (when Store submission planned).

## CI/CD Status
- **Currently:** Manual build and release.
- **Future:** Automate via GitHub Actions (requires signing secrets).
