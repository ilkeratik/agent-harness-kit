---
name: implementing-with-tdd
description: Use when building features, refactoring modules, or executing plan slices across 2+ files. Combines the 6-rung simplicity ladder, deep-module seam design, source-cited API usage, and Red-Green-Refactor TDD.
---
# Implementing with TDD & Deep Modules

Ship the smallest complete change that solves the task cleanly, tested through stable interfaces so speed never turns the codebase into a ball of mud.

## When to Use vs. Skip
- **Use when**: Implementing behavioral logic, parsers, state transitions, API endpoints, data mutations, refactors, or slices from `PLAN.md`.
- **When NOT to use**: Pure copy tweaks, static config edits, or unknown bug root causes (use `diagnosing-systematically` first to lock the repro).

## Gated Execution Loop (Per Vertical Slice)
```markdown
Slice Implementation Progress:
- [ ] Step 1: Map Callers & Docs (read neighbors, grep all callers, verify external API docs)
- [ ] Step 2: Walk Simplicity Ladder & Seam Check (reuse first; extract deep module only for real seams)
- [ ] Step 3: RED — Write failing behavioral test at the module's public interface
- [ ] Step 4: GREEN — Write minimal complete code to pass without breaking callers
- [ ] Step 5: REFACTOR & FLOOR — Deepen/simplify, mark deliberate shortcuts, run verify-floor.sh
```

### Step 1: Map Callers & Ground External APIs
1. Read every file in scope and map callers, exports, fixtures, and tests touching the target symbols (use `kg_impact(symbol)` when `kg_*` tools are active, else `rg`).
2. **Source-Driven Rule**: Never guess framework/SDK flags or post-cutoff API signatures from memory. Verify against installed type definitions (`node_modules` / stdlib headers) or official docs first; flag anything unverified.

### Step 2: Simplicity Ladder vs. Deep Module Seam
Apply `AGENTS.md` Section 3 (YAGNI → In-repo reuse → Stdlib → Existing dep → Minimal code).
- **Avoid Shallow Wrappers**: Never create pass-through helpers, 1-caller interfaces, or `utils/` dumping grounds.
- **When Complexity Is Real**: Design a **Deep Module**—hide rich logic behind a tiny, pure-as-possible interface where dependencies are passed in and results returned out. Read [references/deep-modules-and-seams.md](references/deep-modules-and-seams.md) whenever introducing or reshaping an interface.

### Step 3: RED — Failing Behavioral Test First
- Test **observable behavior through the public seam**, never private internals or mock call-counts.
- Run the single test command and **observe it fail for the expected reason** (missing behavior, not a syntax/import typo). If code was written before the test on non-trivial logic, verify the test actually goes red when that logic is reverted.

### Step 4: GREEN — Smallest Complete Implementation
- Make the test pass with the simplest code that handles edge cases and trust-boundary validation.
- Update all affected callers, types, and fixtures in the same slice—lazy about extra features, never lazy about finishing the blast radius.

### Step 5: REFACTOR & Debt Accounting
- Simplify names using `docs/GLOSSARY.md` terms. Delete dead code rather than commenting it out.
- If taking a pragmatic shortcut with a known scaling/edge limit, annotate inline:
  `// shortcut: <exact limit> — upgrade when <concrete trigger>`
- Run single test → typecheck → `bash scripts/verify-floor.sh` (if present; else run repo lint + test suite, and `kg_ingest(paths=[...changed files])` if `kg_*` tools are active).

## Anti-Rationalization Guards
| Excuse / Trap | Reality & Required Action |
| :--- | :--- |
| "I'll write tests after all 5 files are coded" | Post-hoc tests coupled to implementation details miss edge cases and cement bad interfaces. Test at the seam first. |
| "I'll add an abstract factory/config for future flexibility" | Unrequested flexibility is negative-value code. 1 adapter = inline; 2+ real adapters = seam. |
| "Tests failed on an unrelated type error; I'll `@ts-ignore` it" | Forbidden by `CONSTRAINTS.md`. Fix the root type mismatch or surface the blocker. |