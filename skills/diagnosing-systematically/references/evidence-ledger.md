# Evidence Ledger & Correctness Oracles (Hard Investigations)

Adapted from `morluto/rea` investigation contracts and root-cause tracing discipline. Use when debugging concurrency, performance regressions, distributed state, or unfamiliar/third-party code.

## 1. Epistemic Discipline Rules
1. **Separate Observation from Inference**:
   - `[OBSERVED <file:line | cmd>]` — Directly witnessed in executed output, trace, or exact source line.
   - `[DERIVED]` — Logically guaranteed consequence of observed facts (e.g., type/math invariant).
   - `[INFERRED]` — Plausible hypothesis consistent with evidence so far, not yet proven.
   - `[UNKNOWN — searched <boundary>]` — Unverified; always state *where* you looked because an empty `rg` proves absence **only** within the searched paths/ast.
2. **Static ≠ Runtime**: Reading source code proves static structure, never runtime execution order, env var values, or live network payloads.
3. **Independent Oracle**: Never validate a parser, serializer, or calculation by comparing two wrappers around the same implementation. Pin an independent fixture, raw byte/SQL check, or upstream reference vector.
4. **Performance Bottlenecks**: Before adding a cache, index, or batch layer, measure phase timings and locate the **earliest unnecessary work** at its producer. A measured decision *not* to add complexity is a valid outcome.

## 2. Compact Ledger Format (Keep on Disk for Multi-Pass Bugs)
```markdown
## Investigation Ledger: <Issue / Symptom>
- **RED Oracle**: `<exact command>` → `<observed failure signature>`
- **Facts**:
  - [OBSERVED src/auth/token.ts:84] `expiresAt` is seconds, compared against `Date.now()` milliseconds.
  - [UNKNOWN — searched src/billing/**] Whether webhook retries share the same clock helper.
- **Hypotheses**:
  1. [CONFIRMED] H1: Unit mismatch causes immediate expiry → predicted `expiresAt * 1000` turns oracle GREEN.
  2. [FALSIFIED] H2: Clock skew in container.
- **Dead Ends (Reverted — Do Not Retry)**:
  - `<Attempted patch / approach>` → reverted because `<exact failure signal>`.
- **Residual Unknowns / Cleanup**: `[DEBUG-9c10]` removed; regression test added in `tests/auth/token.test.ts`.
```
