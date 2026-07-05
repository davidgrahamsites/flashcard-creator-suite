# References

## Source Projects
- **ClipartBrowser:** `/Users/appleadmin/Apps/ClipartBrowser` — Image Browser module foundation; license key system (Ed25519, machine-fingerprint).
- **extractimage:** `/Users/appleadmin/Python/extractimage` — Image extraction logic; pull images from `.pptx`.
- **PPT Image Tiler:** `/Users/appleadmin/Apps/PPT Image Tiler` — Tiling logic; grid layout, live preview.
- **License Key Server:** `/Users/appleadmin/Apps/License Key Server` — live at https://license.goodgaryapps.com; the suite activates against it (product flashcard_creator_suite_mac).

## Apple Frameworks
- **SwiftUI:** Native macOS UI (launcher, three tool tabs).
- **AppKit:** Image decoding, file panels, window management.
- **PDFKit:** Extract text from PDF lesson plans.
- **UniformTypeIdentifiers:** Document import filters (PDF, DOCX, PPTX, images, text).

## Third-Party Libraries
- **ZIPFoundation:** Read/write `.docx` and `.pptx` (Office Open XML ZIP packages).
- **OOXML/ECMA-376 Spec:** `.pptx` structure — `word/document.xml`, `ppt/slides/`, relationships, media.

## Image Search APIs
- **Google Images:** `google.com/search?tbm=isch` (full-size via `imgurl` parameter).
- **Baidu Images:** `image.baidu.com` (full-size via `data-objurl` attribute).
- **Bing Images:** `bing.com/images` (full-size via JSON in `.iusc m` markup).
- **Yandex Images:** `yandex.com/images` (full-size via `.serp-item data-bem` JSON).
- **Openverse API:** `api.openverse.org` (Creative Commons images; no key needed).
- **Wikimedia Commons API:** `commons.wikimedia.org/w/api.php` (public domain, educational use).

## External Services
- **App Opener Hub Data Bus:** `http://127.0.0.1:9800` — Fire-and-forget output to other apps. Registry: `~/Library/Application Support/AppOpenerHub/registry.json`. See `~/Apps/App Opener/databus/SKILL.md`.

## File Format References
- **`.docx`:** Office Open XML ZIP. Extract vocabulary text from `word/document.xml`.
- **`.pptx`:** Office Open XML ZIP. Read/write via slide XML, relationships, content types, media.
- **Slide dimensions (PowerPoint EMUs):**
  - Letter portrait: Width 7,772,400 (8.5"), Height 10,058,400 (11").
  - 1 inch = 914,400 EMUs. Pixel conversion: `EMU = pixels × 914400 / 96`.

## Key Repositories
- **ClipartBrowser GitHub:** https://github.com/davidgrahamsites/clipartbrowser (macOS, Windows EN/ZH editions).
- **Flashcard Creator Suite:** `/Users/appleadmin/Apps/Flashcard Creator Suite` (this project).

## Licensing System
- **Machine fingerprint:** One-time activation per computer (no subscriptions).
- **Ed25519 signing:** Private key in `licensing/private.pem` (gitignored). Public key embedded in app.
- **Key issuance:** Use ClipartBrowser's Keygen tool or build new from sources.
- **Future:** License Key Server (Stripe + server-side certificate validation).

## Related Documentation
- **ClipartBrowser deployment-plan.md:** Signing, notarization, CI/CD.
- **ClipartBrowser apple-store.md:** Sandbox entitlements, privacy label, App Review risks.
- **App Opener Hub SKILL.md:** Data Bus integration (fire-and-forget output).
