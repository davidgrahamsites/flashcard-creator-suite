# Agent Guide — Model Routing

## Routing Scheme
**Fable 5** (orchestrator) owns planning, decomposition, integration, and judgment calls.
Everything else routes to cheaper agents that can verify their work independently.

| Task | Agent | Model | Why |
|---|---|---|---|
| Locate code, grep for symbols, search files | Explore | Haiku | Read-only, conclusion-only |
| Implement from a clear spec + self-verify | Coder | Sonnet | The workhorse tier |
| Review any non-trivial diff | Code Reviewer | Opus | Asymmetric: input tokens cheap, bug it catches is not |
| Unknown root cause, or Coder failed ×2 | Debugger | Opus | Escalation beats thrashing |
| Ambiguity, arch, integration, bugs.md entries | Orchestrator inline | Fable 5 | Judgment + full context |

## Decomposition Rules
- **Floor rule (<5 tool calls):** Done inline by orchestrator (agents start cold, re-derive context).
- **Seams, not slices:** Split along verification boundaries (one function, one stage, one bug), never mid-feature.
- **Depth:** Orchestrator → worker (normal shape). Workers report back; orchestrator re-decomposes.
- **Parallel:** Independent units spawned together in one turn.

## Agent Roles for This Project

### Core Logic Agent (Sonnet)
Owns: vocabulary extraction, image trimming, document parsing, PPTX generation (browser + tiler).
Verification: `swift test`.

### UI Agent (Sonnet)
Owns: hub launcher, stage navigation, pipeline stepper, extractor/tiler views.
Verification: `swift build`, packaged `.app` launch.

### Integration Agent (Opus review)
Owns: file handoff between stages, Data Bus calls, pipeline state consistency.
Verification: End-to-end flow from browser export → extractor → tiler.

## Coordination Rules
- Add tests before changing extraction, trimming, or export behavior.
- Keep file formats byte-compatible across all three stages (contract in `Sources/FlashcardSuiteCore/`).
