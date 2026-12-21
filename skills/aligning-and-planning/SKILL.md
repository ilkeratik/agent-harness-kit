---
name: aligning-and-planning
description: Use for ambiguous, underspecified, multi-file (>8 files), multi-subsystem, or high-stakes architecture/schema tasks before writing code. Resolves design forks via targeted grilling, syncs GLOSSARY.md, and persists a compaction-safe PLAN.md with explicit Done-When sprint contracts.
---
# Aligning and Planning

Prevent the #1 engineering failure mode—building the wrong thing fast—without hobbling small changes with ceremony.

## When to Use vs. Skip
- **Use when**: Request is underspecified, touches `>8` files or multiple subsystems, modifies public contracts/schemas/auth/billing, or launches multi-hour autonomous/cloud sessions.
- **When NOT to use**: Clear T0 (`<=2` files) or T1 (`3–8` files) tasks where requirements and seams are obvious from the codebase. Drop straight to `implementing-with-tdd` or `diagnosing-systematically`.

## Gated Workflow
```markdown
Alignment & Plan Progress:
- [ ] Gate 1: Scope & Codebase Recon (read real files/kg_context; check GLOSSARY.md & CONSTRAINTS.md)
- [ ] Gate 2: Premise & Taste Interview (auto-decide routine choices; batch genuine forks)
- [ ] Gate 3: Domain Sync (record ubiquitous terms or 5-line ADRs in docs/GLOSSARY.md)
- [ ] Gate 4: Persist PLAN.md on disk (vertical slices, explicit Done-When contracts, risk tier, DAG)
```

### Gate 1: Scope & Codebase Recon
1. If `kg_*` tools are available, call `kg_context(task, token_budget=3200)` first; otherwise read `docs/GLOSSARY.md`, `CONSTRAINTS.md`, and touched entrypoints/callers. Never interview the user about facts already in the repository.
2. **Fast-Path Escape Hatch**: If recon reveals `<=3` low-risk files with one obvious design, state the plan in 2 lines and proceed directly to implementation.

### Gate 2: Premise & Taste Interview (Relentless on Forks, Silent on Boilerplate)
- **Auto-decide mechanical choices** using repo conventions and simplicity defaults; log assumptions briefly.
- **Challenge shaky premises**: If the request duplicates an existing path or fights the architecture, surface the cost upfront.
- **Batch high-leverage questions** (1–4 concrete multiple-choice options with a recommended default) covering failure semantics, trust boundaries, and explicit YAGNI cuts.

### Gate 3: Domain Sync (`docs/GLOSSARY.md`)
When alignment coins or clarifies a domain concept—or locks a non-obvious tradeoff—update `docs/GLOSSARY.md` (term table + 5-line ADR) so all downstream slices share one vocabulary.

### Gate 4: Persist `PLAN.md` to Disk (Compaction-Proof Sprint Contracts)
Write `PLAN.md` (using [references/plan-template.md](references/plan-template.md)) to disk so context resets, cloud handoffs, or subagents never lose state:
- **Explicit `Done When` Criteria** (*Opus 5.6* pattern): Every slice defines concrete, executable exit criteria (`Red → Green Check` + observable invariant) rather than micromanaged sub-steps.
- **Vertical Tracer-Bullet Slices**: Slice end-to-end (contract → logic → seam test → wiring) with explicit `Owned Files`, `Depends on` edges, and diff `Risk Tier` (`LOW` / `MEDIUM` / `HIGH`).
- **Front-Loaded Permissions & Cache Stability**: Confirm required runners, credentials, and sandbox permissions exist upfront—and keep model/effort/static prompt prefix stable across the run to preserve prompt caching.
- **Provenance & Handoff**: If `kg_*` tools are active, run `kg_verify(PLAN.md)` before editing. Execute `>=2`-slice plans via `orchestrating-agentic-workflows`.

## Gotchas & Anti-Rationalization Guards
| Trap | Reality & Action |
| :--- | :--- |
| Asking 15 questions `rg` could answer | Recon first; ask humans only genuine product/architecture forks. |
| Keeping plans only in chat history | Long runs compact or reset context. Disk-backed `PLAN.md` preserves exact contracts. |
| Planning horizontal layers (types → DB → UI) | Hides integration bugs until the end. Always slice vertically. |
