<!-- NATIVE ADAPTATION: this project is a native SwiftUI macOS app, not a web frontend. The
DESIGN.md spec's frontmatter `components` sub-schema (backgroundColor/textColor/rounded/padding
as CSS-like props) and the `.impeccable/design.json` sidecar (HTML/CSS snippets for a browser
shadow-DOM live panel) assume a web rendering target that doesn't exist here — there is no
browser, no CSP, no Stitch live panel for a compiled .app. Colors/typography/rounded/spacing
tokens below are kept because they map cleanly to SwiftUI (Color roles, Font text styles, corner
radius constants); `components` and the sidecar are omitted rather than faked. Navigation/view
structure lives in architecture.md; this file is strictly the visual system. -->
---
name: Flashcard Creator Suite
description: Native macOS pipeline app — word list to printable classroom flashcards in minutes.
colors:
  accent: "system accentColor (no custom AccentColor asset — resolves to the user's macOS system accent color, default blue)"
  label-primary: "Color.primary (system label, dynamic light/dark)"
  label-secondary: "Color.secondary (system secondary label, dynamic light/dark)"
  label-tertiary: "Color.tertiary (system tertiary label, dynamic light/dark)"
  surface-bar: ".bar material (title bar / top bar background)"
  surface-window: ".background (system window background, dynamic light/dark)"
  surface-elevated: ".regularMaterial (translucent panels: license window, hero card)"
  status-success: "Color.green (export success, completed pipeline step)"
  status-error: "Color.red (validation errors, failed export)"
  status-warning: "Color.orange (rate-limit / caution states)"
typography:
  display:
    fontFamily: "SF Pro (system default), some .system(size:weight:design: .rounded) for hero numerics"
    fontSize: "26–48pt (custom sizes, hero/icon contexts only)"
  title:
    fontFamily: "SF Pro (system default)"
    fontSize: ".largeTitle / .title2.bold() / .title3.bold()"
  body:
    fontFamily: "SF Pro (system default)"
    fontSize: ".body (implicit default), .callout for secondary copy"
  label:
    fontFamily: "SF Mono for technical/monospaced values, SF Pro for UI labels"
    fontSize: ".caption / .caption2, .monospacedDigit() for counters"
rounded:
  xs: "4pt"
  sm: "6pt"
  md: "8-10pt"
  lg: "12-14pt"
  xl: "18pt"
spacing:
  xs: "6pt"
  sm: "8pt"
  md: "12-14pt"
  lg: "16-18pt"
  xl: "20-24pt"
  xxl: "32-40pt"
---

# Design System: Flashcard Creator Suite

## 1. Overview

**Creative North Star: "The Well-Made System Utility"**

This is a native macOS tool a busy ESL/language teacher reaches for between classes, not a creative app they linger in. Every screen exists to move one artifact — a word list — through a short, visible pipeline (Browser → Extractor → Tiler, or a standalone tool) and back out as a printable `.pptx`. The interface earns trust the way a well-made system utility does: by using standard macOS controls, system colors, and system typography instead of inventing custom chrome, and by never asking for more attention than the task requires. This system explicitly rejects the "generic clipart/shareware" look — the exact category `PRODUCT.md`/`marketing.md` position this $29 premium app against — which means no dated skeuomorphism, no cluttered toolbars, no cheap icon sets, nothing that reads as a free bundled utility.

**Key Characteristics:**
- 100% system-semantic colors today (`.primary` / `.secondary` / `.tertiary`, `Color.accentColor`, `.bar` / `.regularMaterial`) — zero custom hex values or `AccentColor` asset currently defined.
- System typography only: SF Pro for UI text, SF Mono for technical values (machine ID, log output), always via `.font(.title2.bold())`-style semantic text styles, not raw point sizes, except a handful of deliberately oversized hero/icon numerics (26–48pt).
- Flat, materials-based depth (`.regularMaterial`, `.bar`) — no custom drop shadows anywhere in the codebase.
- A loose-but-consistent corner-radius vocabulary (4 / 6 / 8 / 10 / 12 / 14 / 18pt) and spacing vocabulary (6 / 8 / 12 / 14 / 16 / 18 / 20 / 24 / 32 / 40pt) — not a strict 4pt/8pt grid, but no arbitrary one-off values either.

## 2. Colors

The palette is entirely macOS system semantic colors and materials today — there is no custom brand palette. This is a legitimate "restrained" strategy for a native utility, but it also means the app currently has **no distinct visual identity** beyond default AppKit chrome, which works against the "premium, not generic-shareware" anti-reference: a teacher can't visually tell this apart from any other unbranded SwiftUI app at a glance.

### Primary
- **System Accent** (`Color.accentColor`, no custom `AccentColor` asset — currently whatever blue/multicolor the user's Mac is set to): used for primary buttons, active pipeline-step highlighting, links, and the license activation icon. Because there's no custom `AccentColor` asset, this is the single biggest opportunity to give the app a distinct identity — see Do's and Don'ts.

### Neutral
- **Primary Label** (`Color.primary`): default text, active/selected states (file names once chosen, current pipeline step).
- **Secondary Label** (`Color.secondary`): the dominant text color in the app — placeholders ("No .pptx selected"), captions, helper copy, unselected pipeline steps. Used 34 times across the codebase; the workhorse neutral.
- **Tertiary Label** (`Color.tertiary`): least-emphasis decoration (chevron separators in the pipeline stepper).
- **Bar Material** (`.bar`): the top bar / title bar background behind the back-to-hub button and pipeline stepper.
- **Window Background** (`.background`): default content background, used sparingly and explicitly (e.g. behind slide previews) rather than as a blanket app background.
- **Regular Material** (`.regularMaterial`): translucent elevated surfaces — the license activation panel, hero pipeline card, and circular icon badges.

### Status
- **Success Green** (`Color.green`): completed pipeline steps, successful export/activation messages.
- **Error Red** (`Color.red`): validation errors, failed exports, "no license" state.
- **Warning Orange** (`Color.orange`): caution states (e.g. rate-limited).

### Named Rules
**The System-First Rule.** Every color in this app is a system semantic role, not a fixed value — this is correct and should stay true for anything that reacts to the user's OS-level dark mode, accent color, or accessibility contrast settings. It should NOT be used as an excuse to skip a deliberate primary brand color; see Don'ts.

## 3. Typography

**Display Font:** SF Pro (system default) — no custom font is loaded anywhere in the app.
**Body Font:** SF Pro (system default), via semantic text styles (`.callout`, `.caption`).
**Label/Mono Font:** SF Mono, via `.font(.system(.caption, design: .monospaced))`, for machine IDs, log output, and other technical values.

**Character:** Entirely default system typography — correct for a native macOS utility app; the type system should stay invisible rather than call attention to itself.

### Hierarchy
- **Display** (26–48pt, `.system(size:weight:design:)`, hero/icon contexts only): the Math Tiler's counting numerals and a handful of large glyph badges. The only place raw point sizes are used instead of semantic text styles.
- **Title** (`.largeTitle`, `.title2.bold()`, `.title3.bold()`): screen titles ("PPT Image Tiler", "Math Game Tiler") and the license window headline.
- **Headline** (`.headline`): section labels inside GroupBoxes ("Input", "Output Folder"), image counts.
- **Body** (implicit `.body` default, `.callout` for secondary): descriptive copy under screen titles, helper text.
- **Label** (`.caption` / `.caption2`, `.monospacedDigit()` for counters): captions, file counts, timestamps, machine-ID display.

### Named Rules
**The Semantic-Style Rule.** Use `.title2.bold()` / `.headline` / `.caption`, not raw `.system(size: N)`, everywhere except deliberate hero numerics. Raw point sizes bypass Dynamic Type and accessibility text scaling — every current raw-size usage is already scoped to icon-like display numerals, not to running UI text; keep it that way.

## 4. Elevation

Flat, materials-based depth — there is no custom `shadow()` modifier anywhere in the codebase. Depth comes from translucency (`.regularMaterial`, `.bar`) layered over the window background, plus a single `shadow(radius: 6)` used only for the live slide-preview mockups (the white "paper" rectangle behind flashcard/tile previews), which is a deliberate case of representing a physical printed page, not a UI-chrome shadow.

### Shadow Vocabulary
- **Print-preview shadow** (`shadow(radius: 6)`): applied only to the white slide-preview rectangle in Tiler/Math Tiler, simulating a sheet of paper. Not used anywhere else.

### Named Rules
**The Flat-Chrome Rule.** UI chrome (buttons, panels, cards) never gets a custom shadow — depth comes from system materials only. The one exception (print-preview shadow) exists because it represents a physical object, not because it's decorating an interactive element.

## 5. Components

### Buttons
- **Shape:** system default (macOS automatically rounds bordered/prominent buttons; no custom `cornerRadius` on any `Button`).
- **Primary:** `.buttonStyle(.borderedProminent)` — used for the single forward-moving action per screen ("Extract Images", "Create PowerPoint", "Continue to Tiler").
- **Secondary/Navigation:** `.buttonStyle(.plain)` for icon/nav-style buttons (back-to-hub pill), `.buttonStyle(.borderless)` for secondary in-line actions (Reveal in Finder, Send to X).
- **Hover/Focus:** system default AppKit hover/focus treatment — not custom-styled.

### Panels (GroupBox)
- **Corner Style:** system `GroupBox` default rounding.
- **Background:** system content background inside a labeled box ("Input", "Output Folder", "Log").
- **Internal Padding:** 8pt typical.
- Used instead of custom "cards" for any grouped input — consistent with the Named Rule below.

### Hero/Icon Badges
- **Corner Style:** `RoundedRectangle(cornerRadius: 12–18)` or `Circle()`, filled with `.regularMaterial`.
- **Use:** the hub's hero pipeline card and per-tool icon badges — the app's only deliberately "designed" (non-default-AppKit) surface.

### Pipeline Stepper
- **Style:** horizontal `HStack` of step chips (icon + label), chevron-separated, current step highlighted with `Color.accentColor.opacity(0.15)` capsule fill and full-opacity label; completed steps show a green checkmark; future steps sit at `.secondary`.
- This is the app's signature component — the one place state (current/completed/upcoming) is communicated purely through color + icon substitution rather than a new control type.

### Navigation (Back-to-Hub)
- **Style:** `.buttonStyle(.plain)` pill (`Capsule()` background, `.quaternary` material), icon + "Hub" label, top-left of every non-hub screen.

## 6. Do's and Don'ts

### Do:
- **Do** keep every color a system semantic role (`Color.primary/.secondary/.tertiary`, materials) so the app tracks the user's dark mode and accessibility contrast settings automatically — this is already correct throughout the codebase.
- **Do** use `GroupBox` for grouped inputs rather than a custom card component — matches native macOS conventions and avoids inventing chrome, per PRODUCT.md's "Native over custom" principle.
- **Do** reserve custom point sizes and non-default shadows for the two deliberate exceptions already in the app (hero/icon numerics, print-preview page shadow) — don't let either creep into general UI chrome.
- **Do** keep the pipeline stepper's color+icon state language (accent capsule = current, green check = done, secondary = upcoming) as the app's one signature interaction pattern.

### Don't:
- **Don't** replicate a "generic clipart/shareware" look — no dated skeuomorphism, no cluttered toolbars, no cheap-feeling icon sets, nothing that reads as a free bundled utility rather than a $29 premium purchase (verbatim anti-reference from PRODUCT.md).
- **Don't** add gamified visual flourish (badges, confetti, playful mascots) — PRODUCT.md's brand personality is "efficient, calm, trustworthy," not delightful-for-its-own-sake.
- **Don't** add custom drop shadows to buttons, panels, or cards — this app is flat-by-default; a shadow on UI chrome (vs. the one physical-page exception) would break the established Flat-Chrome Rule.
- **Don't** ship a screen with no primary/prominent action, or more than one `.borderedProminent` button per screen — the one-forward-action-per-screen pattern is what keeps a short, interrupted teacher session moving.
- **Don't** leave the app's only "brand" surface as the system default accent color indefinitely — a custom `AccentColor` asset (still following the System-First Rule: define it as a Color Set with light/dark/high-contrast variants, not a single hardcoded hex) is the highest-leverage single change to stop the app from looking like every other default SwiftUI app.
