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
- **System:** Good Gary Apps License Server (`https://license.goodgaryapps.com`), product code `flashcard_creator_suite_mac`.
- **Normal path — Stripe purchase:** keys are sold via Stripe. The Stripe price's metadata (`gga_product_code = flashcard_creator_suite_mac`) is mapped to a license policy in the server's admin dashboard; a successful purchase auto-generates and emails the license key with zero manual steps. See `~/Apps/License Key Server/INTEGRATION.md` for the onboarding recipe (policy → product → price mapping).
- **Customer workflow:** customer receives the key by email, pastes it into the in-app activation screen; the app activates against the server directly (no developer involvement, no network call needed for anything except activate/check-in/deactivate).

### Comp / giveaway licenses (admin)
For support cases, reviewers, or giveaways, mint a license directly without a Stripe purchase:

```bash
curl -s -X POST https://license.goodgaryapps.com/admin/licenses \
  -H "Authorization: Bearer $GGA_ADMIN_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"product_code":"flashcard_creator_suite_mac","email":"<recipient>"}'
```

Returns `{"license_key": "GGA-...", ...}`. The key is emailed to `<recipient>` by the server and can be revoked at any time from the admin dashboard's Licenses tab (or via the admin API) — revocation takes effect the next time the customer's app checks in.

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
3. **Licensing:** Mint a test license via the admin API, activate a fresh install against `license.goodgaryapps.com`, verify unlock, check-in, and deactivate.
4. **Export verification:** Open PowerPoint in Keynote, PowerPoint, Google Slides; verify layout, images, labels.

## Current Gaps Before 1.0
- [ ] Code signing with Developer ID.
- [ ] Notarization workflow (requires App-Specific Password).
- [ ] Custom app icon (replace system placeholder).
- [ ] App Store bundle ID registration (when Store submission planned).

## CI/CD Status
- **Currently:** Manual build and release.
- **Future:** Automate via GitHub Actions (requires signing secrets).
