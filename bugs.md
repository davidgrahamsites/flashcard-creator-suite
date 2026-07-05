# Bugs And Fixes

This file records user-reported bugs or workflow problems and the fix applied.

## Format Template
```
## YYYY-MM-DD

### Issue Title
- Symptom: What the user observed.
- Root cause: Why it happened (if known).
- Fix: What was changed (file, lines, method).
- Verification: How to confirm the fix works.
```

---

## 2026-07-04

### Extractor ignored presentation slide order (fixed)
- Symptom: Extracting a .pptx whose slides had been reordered (or had gaps in internal numbering) produced files labeled in slide-filename order, not the order the user sees in PowerPoint.
- Root cause: `PPTXImageExtractor` sorted `slideN.xml` filenames numerically instead of reading `p:sldIdLst` in ppt/presentation.xml.
- Fix: `orderedSlidePaths(in:)` resolves sldIdLst through presentation.xml.rels, with filename-order fallback (PPTXImageExtractor.swift).
- Verification: `testHonorsPresentationSlideOrder` in PPTXImageExtractorTests.

### License initially unlocked by ClipartBrowser's key file (fixed)
- Symptom: Fresh install skipped the activation screen on machines with an activated ClipartBrowser.
- Root cause: Copied `LicenseManager` still stored the license at `Application Support/ClipartBrowser/license.txt`.
- Fix: Path changed to `Application Support/FlashcardCreatorSuite/license.txt` (LicenseManager.swift). Keys from the same keygen still validate.
- Verification: Fresh launch shows ActivationView; keygen-minted key for this machine's fingerprint activates.
- **(superseded 2026-07-05: offline licensing replaced by License Key Server activation)**

## Known limitations (accepted, low risk)
- Extractor writes SVG pictures twice (PNG fallback + SVG both carry `r:embed`) and skips externally linked (`r:link`) images. Standard raster decks are unaffected.
- Extractor's rels parser only matches self-closing `<Relationship …/>` tags — the form PowerPoint always writes.
- ExtractorView's log pane can show the final "N images" status before the last per-file lines flush (cosmetic ordering only).
