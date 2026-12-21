---
name: implementing-with-tdd
description: Use when building features, refactoring modules, or executing plan slices across 2+ files. Combines the 6-rung simplicity ladder, deep-module seam design, property-based and differential invariants, source-cited API usage, and Red-Green-Refactor TDD.
---
# Implementing with TDD & Deep Modules

Ship the smallest complete change that solves the task cleanly, tested through stable public seams so velocity never degrades architecture.

## When to Use vs. Skip
- **Use when**: Implementing behavioral logic, parsers, state transitions, API endpoints, data mutations, refactors, migrations, or slices from `PLAN.md`.
- **When NOT to use**: Pure copy tweaks, static config edits, or unknown bug root causes (use `diagnosing-systematically` first to lock the `RED` repro).

## Gated Execution Loop (Per Vertical Slice)
```markdown
Slice Implementation Progress:
- [ ] Step 1: Map Callers & Docs (blast radius + verify external SDK/API signatures from source)
- [ ] Step 2: Simplicity Ladder & Deep Module Seam (reuse first; pull complexity downward)
- [ ] Step 3: RED — Failing behavioral/property/differential test across the public seam
- [ ] Step 4: GREEN — Minimal complete implementation + trust-boundary validation + all callers
- [ ] Step 5: REFACTOR & FLOOR — Glossary naming, zero skipped tests/[DEBUG-], verify-floor.sh
```

### Step 1: Map Callers & Ground External APIs
1. Map callers, exports, fixtures, and tests touching target symbols (`kg_query(symbol, mode="impact")` when `kg_*` tools are active, else `rg -n`).
2. **Source-Driven Rule**: Verify framework/SDK signatures against installed type definitions or official docs—never guess flags from memory.

### Step 2: Simplicity Ladder vs. Deep Module Seam
Apply `AGENTS.md` Simplicity Ladder (YAGNI → Reuse → Stdlib → Existing Dep → Minimal Deep Code → New Dep):
- **Avoid Shallow Wrappers**: No 1-caller pass-through helpers or `utils/` dumping grounds.
- **Design Deep Modules**: Hide internal complexity behind a tiny, pure-as-possible interface (Functional Core, Imperative Shell). Read [references/deep-modules-and-seams.md](references/deep-modules-and-seams.md) when introducing or reshaping boundaries.

### Step 3: RED — High-Leverage Seam Tests First
- Test **observable behavior across the public seam**, never mock call-counts or private state:
  - **Behavioral / E2E seam test** for new features and workflows.
  - **Property-based invariant test** (`Hypothesis`, `fast-check`, `proptest`) for parsers, state ledgers, and tricky boundary math.
  - **Differential parity test** (old vs. new on identical inputs) for refactors and migrations.
- Run the single test command and witness `RED` for the expected behavioral reason.

### Step 4: GREEN — Smallest Complete Implementation
- Pass the test with minimal clean code, validating untrusted inputs at boundaries and updating every affected caller/fixture in the same slice.

### Step 5: REFACTOR & Verifier-Honest Floor
- Align names with `docs/GLOSSARY.md`; annotate deliberate limits as `// shortcut: <limit> — upgrade when <trigger>`.
- **Never weaken the judge**: Never add `.skip` / `@pytest.mark.skip` or `@ts-ignore` to force green. Run targeted tests → `bash scripts/verify-floor.sh` (and `kg_ingest(paths=[...])` when `kg_*` tools are active).

## Gotchas
- **Mock-tautology tests**: A test that mocks the collaborator and asserts the mock was called passes even when production wiring is broken—test through the real seam or an in-memory fake.
