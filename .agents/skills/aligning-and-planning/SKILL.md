---
name: aligning-and-planning
description: Use for ambiguous, underspecified, multi-file (>8 files), multi-subsystem, or high-stakes architecture/schema tasks before writing code. Resolves design forks via targeted grilling, syncs GLOSSARY.md, and persists a compaction-safe PLAN.md of vertical tracer-bullet slices.
---
# Aligning and Planning

Prevent the #1 engineering failure mode—building the wrong thing fast—without drowning small changes in ceremony.

## When to Use vs. Skip
- **Use when**: Request is underspecified, touches `>8` files or multiple subsystems, modifies public contracts/schemas/auth/billing, or requires parallel subagents.
- **When NOT to use**: Clear T0 (`<=2` files) or T1 (`3–8` files) tasks where requirements and seams are already obvious from the codebase. Drop straight to `implementing-with-tdd` or `diagnosing-systematically`.

## Gated Workflow
Copy and track this checklist:
```markdown
Alignment & Plan Progress:
- [ ] Gate 1: Scope & Codebase Recon (read real files, check GLOSSARY.md & CONSTRAINTS.md)
- [ ] Gate 2: Premise & Taste Interview (auto-decide routine choices; batch genuine forks)
- [ ] Gate 3: Domain Sync (record new ubiquitous terms or compact ADRs in docs/GLOSSARY.md)
- [ ] Gate 4: Persist PLAN.md on disk (vertical slices, verification commands, dependency DAG)
```

### Gate 1: Scope & Codebase Recon
1. If `kg_*` tools are available, call `kg_context(task, token_budget=3200)` first; otherwise read `docs/GLOSSARY.md`, `CONSTRAINTS.md`, and the actual entrypoints/callers touched. Never interview the user about facts already sitting in the repository.
2. **Fast-Path Escape Hatch**: If recon reveals the change is actually `<=3` low-risk files with one obvious design, tell the user in 2 lines and ask to fast-path directly to implementation.

### Gate 2: Premise & Taste Interview (Relentless on Forks, Silent on Boilerplate)
Walk the design tree before proposing tasks:
- **Auto-decide mechanical choices** using repo conventions and completeness/simplicity defaults; log those assumptions briefly.
- **Challenge shaky premises**: If the requested feature duplicates an existing path or fights the architecture, surface the assumption and cost upfront.
- **Ask high-leverage questions** (1–4 structured questions at a time, offering concrete options + a recommended default) until edge cases, failure semantics, trust boundaries, and out-of-scope cuts are settled.

### Gate 3: Domain Sync (`docs/GLOSSARY.md`)
Whenever alignment coins or clarifies a domain concept—or locks a non-obvious architectural tradeoff—update `docs/GLOSSARY.md` immediately (term table + 5-line ADR) so downstream implementation and future sessions share one concise vocabulary.

### Gate 4: Persist `PLAN.md` to Disk (Compaction-Proof Execution Map)
Write `PLAN.md` (using [references/plan-template.md](references/plan-template.md)) to disk so `/clear`, context compaction, or subagent handoffs never lose state.
- **Vertical Tracer-Bullet Slices**: Break work into small end-to-end slices (schema → logic → seam test → wiring), never horizontal layers ("write all types, then all DB, then all tests").
- **Junior-Proof Specificity**: Each slice names exact file paths to edit/create, the interface contract, the exact verification command that proves the slice works, and `depends_on` edges so independent slices can run in parallel subagents without file collisions.
- **Reasoning Sandwich**: Use a high-reasoning model tier for Gate 2/4 planning and final `verifying-and-reviewing`; delegate mechanical recon or bounded, independent slices to a faster/lighter tier when your harness supports model routing.
- **Provenance, Feasibility & Handoff**: Confirm required tools/runners/credentials exist before committing to slices. If `kg_*` tools are active, run `kg_verify(PLAN.md)` and fix every error before editing. For `>=2`-slice plans, execute via `orchestrating-agentic-workflows` (fresh context / subagent per slice reading `PLAN.md` directly).

## Anti-Rationalization Guards
| Excuse / Trap | Reality & Required Action |
| :--- | :--- |
| "I'll ask 15 questions just to be thorough" | Asking what `rg` or reading 3 files would answer wastes human attention. Recon first. |
| "The plan lives in chat history, no file needed" | Long chats compact and rot. Disk-backed `PLAN.md` cuts post-compaction recovery by >60%. |
| "I'll plan horizontal layers (models, services, UI)" | Horizontal layers hide integration bugs until the final step. Slice vertically. |