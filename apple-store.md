# Mac App Store Readiness

## Bundle ID & Code Signing
- [ ] **Bundle ID:** `com.flashcardcreatorsuite.app` — register in App Store Connect.
- [ ] **Team ID:** Register with Apple Developer Program.
- [ ] **Code signing:** Build with "Developer ID Application: Your Name" (see `deployment-plan.md`).
- [ ] **Notarization:** Notarize and staple before upload.

## Sandbox Entitlements
Add to `Entitlements.plist`:
```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>com.apple.security.app-sandbox</key>
    <true/>
    <key>com.apple.security.files.user-selected.read-write</key>
    <true/>
    <key>com.apple.security.network.client</key>
    <true/>
    <key>com.apple.security.network.outbound</key>
    <true/>
</dict>
</plist>
```

## Privacy Nutrition Label
Answer in App Store Connect:
- **Photos & Videos:** Yes (document/image import).
- **User ID / Device ID / Crash Data / Diagnostics:** No (local-only machine fingerprint; no telemetry).
- **Justification:** All processing local. Network access only to Google/Baidu/Bing/Yandex image search (user controls engine). Machine fingerprint never sent to developer.

## App Store Metadata

**Name:** Flashcard Creator Suite  
**Subtitle:** "Vocabulary Slides & Print Materials"

**Description:**
*Create custom flashcard PowerPoints from word lists, extract images for reuse, and tile them for classroom printing. One app, three tools—no subscriptions, no cloud.*

**Keywords:** flashcards, vocabulary, PowerPoint, teachers, ESL, flashcard maker

**Category:** Productivity / Education  
**Age Rating:** 4+

**Screenshots (5 required):**
1. Import window (drag-and-drop document).
2. Vocabulary extraction (word list review).
3. Image search in embedded browser.
4. Flashcard preview (layout before export).
5. Tiled print materials preview (grid layout).

## Privacy Policy
```
Flashcard Creator Suite Privacy Policy

We do not collect, transmit, or share personal data.
The app runs offline except for web image searches.

License activation uses machine fingerprint (local-only, never shared).
Images are downloaded from Google, Baidu, Bing, Yandex (user controls search engine).
You are responsible for verifying image licenses before classroom/commercial distribution.

Last updated: [Date]
```

## App Review Risks

### Guideline 5.2.2 — Scraping Third-Party Services
**Risk:** Medium. Apple flags apps that bypass search engines' terms of service.

**Our approach:** The app does NOT scrape. It displays search results in a standard `WKWebView` (Safari-like browser). User selects the engine and initiates downloads via the search interface.

**Mitigation:** In description, state: *"Images sourced from user-selected search engines (Google, Baidu, Bing, Yandex). Embedded browser; user controls engine and previews images before download."*

### Guideline 2.5.2 — Intellectual Property
**Risk:** Low. We do not bundle copyrighted images or help infringe copyright.

**Mitigation:** Add in-app disclaimer on activation screen: *"Images from search engines may be subject to copyright. Verify licenses before classroom/commercial distribution."*

## Current Gaps
- [ ] Bundle ID registered in App Store Connect.
- [ ] Code signing certificate and team ID.
- [ ] Notarization completed.
- [ ] Custom app icon (currently system placeholder).
- [ ] Privacy policy URL hosted.
- [ ] Screenshots and optional video preview recorded.

## Submission Checklist
1. [ ] Bundle ID created in App Store Connect.
2. [ ] Code signing certificate generated (Developer ID).
3. [ ] Notarization completed locally.
4. [ ] Sandbox entitlements added and tested.
5. [ ] Privacy nutrition label completed.
6. [ ] Metadata entered (name, description, keywords, category).
7. [ ] Screenshots uploaded.
8. [ ] Privacy policy URL added.
9. [ ] Build archive uploaded via Xcode or Transporter.
10. [ ] Click "Submit for Review."

## Post-Review
- If rejected on Guideline 5.2.2, strengthen user-control language or reposition as "Image Picker Tool."
- If approved, monitor reviews and plan updates (bug fixes, feature requests).
