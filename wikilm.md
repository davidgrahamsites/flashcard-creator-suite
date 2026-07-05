# WikiLM — LLM Memory Wiki

## What It Is
A durable, cross-session memory wiki for this codebase. Organized by conceptual domain (not by file), it lives in `llm_memory/wiki/` and is the first thing an AI agent reads before changing code.

The wiki records architectural decisions, business-domain constraints, and hidden assumptions—things not easily derivable from the code itself. It **supplements** (not replaces) claude.md, restart.md, and bugs.md.

## Layout
```
llm_memory/wiki/
├── index.md                      # Table of contents
├── log.md                        # Append-only changelog
├── architecture/
│   ├── licensing.md              # License Key Server activation (Ed25519 certificates)
│   ├── pipeline-stages.md        # Hub → Browser → Extractor → Tiler flow
│   ├── file-handoff.md           # State machine + file passing between stages
│   ├── pptx-formats.md           # OOXML structure, embedded images
│   └── data-bus.md               # Localhost fire-and-forget integration
├── domains/
│   ├── teacher-workflow.md       # Import → review → search → export
│   ├── image-sources.md          # Google/Baidu/Bing/Yandex picker
│   ├── vocabulary-extraction.md  # "Vocabulary" / "Key Words" sections
│   ├── image-tiling.md           # Near-square grid, 1–30 tiles, padding
│   └── image-trimming.md         # White-padding removal heuristic
└── meta/
    └── why-wiki.md               # Why async memory is needed
```

## Rules
1. **Read before coding:** Start any feature work with `llm_memory/wiki/index.md`.
2. **Wikilinks:** Pages reference each other with `[[page-name]]`. Non-existent links mark something worth documenting later (not an error).
3. **Update with code changes:** If code changes a wiki page, update that page and append a dated entry to `log.md`.
4. **Frontmatter:** Every page starts with:
   ```markdown
   ---
   title: Human-readable page title
   updated: YYYY-MM-DD
   tags: [tag1, tag2]
   ---
   ```
5. **Keep it local:** Wiki lives in `.gitignore` (add `llm_memory/` if not present). **Never commit**.
6. **Record the *why*:** Document decisions and constraints not obvious from code. "We cache images in memory because network is slow" or "License check runs on launch to prevent UI flicker."

## Bootstrapping the Wiki

To create the wiki:

1. Create `llm_memory/wiki/` directory.
2. Create `llm_memory/wiki/index.md`:
   ```markdown
   # Flashcard Creator Suite Memory Wiki

   ## Architecture
   - [[licensing]] — Ed25519 machine activation
   - [[pipeline-stages]] — Hub → Browser → Extractor → Tiler flow
   - [[file-handoff]] — State machine + file passing
   - [[pptx-formats]] — OOXML, embedded images
   - [[data-bus]] — Localhost fire-and-forget

   ## Domains
   - [[teacher-workflow]] — Import → review → search → export
   - [[image-sources]] — Google/Baidu/Bing/Yandex picker
   - [[vocabulary-extraction]] — Section detection
   - [[image-tiling]] — Near-square grid, 1–30 tiles
   - [[image-trimming]] — White-padding removal

   ## Meta
   - [[why-wiki]] — Rationale for async memory
   - [[log]] — Changelog
   ```

3. Create `llm_memory/wiki/log.md` (header + append-only entries).
4. Create stub pages (one per link above) with frontmatter + placeholder content.
5. Add `llm_memory/` to `.gitignore`.

## Suggested Starter Pages

### [[licensing]]
- Ed25519 public/private key setup (public key embedded, private key in ClipartBrowser repo).
- Machine fingerprint = Hardware UUID + MAC address (hashed).
- Activation workflow: customer buys via Stripe (or admin comps a key) → pastes GGA key in app → server returns Ed25519-signed certificate → app verifies + renews via check-in.
- Rationale: One-time, offline, no call-home, no subscription.
- Constraint: Private key must never leak (impacts all issued keys).

### [[pipeline-stages]]
- Hub view: launcher with three tool cards + hero pipeline card.
- Each stage is a full-screen view (browser, extractor, tiler).
- Navigation: one stage at a time, stepper indicator, back-to-hub button.
- Chained flow: browser export → extractor input (pre-populated) → tiler input (pre-populated).

### [[file-handoff]]
- PipelineState (@StateObject) tracks active stage + file passing.
- Browser exports PPT → Extractor receives path + opens input picker.
- Extractor outputs folder → Tiler receives path + opens folder picker.
- Rationale: Preserves user intent, avoids duplicate "save as" dialogs.

### [[teacher-workflow]]
- Typical flow: Open lesson plan (PDF/DOCX) → Review vocabulary words → For each word, search images in embedded browser → Review flashcard preview → Export to PowerPoint.
- Each stage also works standalone from the hub.
- Rationale: Teachers need editorial control before committing images.

### [[image-tiling]]
- User picks image folder → sets tile count (1–30) + orientation (portrait/landscape) + padding (0.2in).
- App generates grid layout (near-square): ceil(sqrt(N)) columns, N rows as needed.
- Live preview pane updates as settings change.
- Rationale: Speed up creation of tiled study materials without manual layout.

## Example log.md Entry
```markdown
# Wiki Changelog

- [2026-07-04] Created initial wiki with 5 starter pages.
- [2026-07-10] Updated [[pipeline-stages]] after UI refactor: stage indicator now shows numeric steps (1/2/3), not labels.
- [2026-07-15] Added [[image-trimming]] to document white-padding algorithm (connected-component analysis vs. threshold).
```

## When to Update the Wiki
- **New feature added** → Create a page or update relevant pages.
- **Bug fixed** → If fix reveals a hidden assumption, record it.
- **Refactor completed** → Update affected pages.
- **Code review feedback** → If a reviewer questions a design choice, record the answer.

## Linking to Other Memory Systems
- **claude.md:** High-level project overview, engineering principles.
- **restart.md:** Current state, build commands, project structure.
- **bugs.md:** User-reported bugs and fixes.
- **wikilm.md (this file):** Conceptual decisions, constraints, "why" behind architecture.

Example: A bug fix might say "see [[image-trimming]]" for context on the feature.
