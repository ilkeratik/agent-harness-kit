---
name: verifying-and-reviewing
description: Use before declaring any non-trivial code change, bug fix, or PR complete. Runs risk-tiered base-branch verification (E2E/property/differential + spec compliance + architecture), spawns a fresh-context adversarial reviewer on medium/high-risk diffs, checks runtime/visual legibility, and enforces deterministic floor checks.
---
# Verifying and Reviewing

Never let the same context window that wrote the code grade its own homework unchecked—and never let a diff weaken the rules or tests used to judge it.

## When to Use vs. Skip
- **Use when**: Completing a feature, refactor, bug fix, `PLAN.md` milestone, or any change touching `>=2` files, public contracts, auth/billing, automations, or UI.
- **When NOT to use**: Single-line typo/comment edits or pure read-only research—and **never** run a secondary reviewer after every individual tool call (*Unhobbling* anti-pattern: +89% token cost for zero accuracy gain).

## Gated Verification Loop
```markdown
Verification & Review Progress:
- [ ] Gate 1: Computational Floor & Base-Branch Integrity (verify-floor.sh, zero [DEBUG-], zero skipped tests)
- [ ] Gate 2: High-Leverage Verification Pillars (E2E journey / property invariants / differential parity)
- [ ] Gate 3: Risk-Tiered Adversarial Review (LOW: single-pass | MEDIUM/HIGH: isolated high-effort reviewer)
- [ ] Gate 4: Runtime / Visual Legibility (CLI/API execution -> DOM/console -> targeted visual check)
- [ ] Gate 5: Provenance & Honest Verification Stamp (kg_ingest + kg_verify; record verified_by evidence)
```

### Gate 1: Computational Floor & Verifier Integrity
1. Run `bash scripts/verify-floor.sh` (if present) plus repo typecheck, linter, and affected test suites.
2. **Base-Branch Verifier Honesty**: Compare against the base branch to confirm the diff did **not** pass by weakening assertions, adding `.skip` / `@pytest.mark.skip`, or relaxing `verify-floor.sh` / `CONSTRAINTS.md` / hooks.

### Gate 2: Beyond-Unit Verification Pillars (Compare Against Spec, Not Own Code)
Re-read the original user prompt and `PLAN.md` `Done When` criteria line-by-line, and match test depth to change type:
- **End-to-End (E2E) Journey**: Exercise the real user/CLI/API flow across wiring boundaries (unit mocks hide integration breakage).
- **Property-Based Invariants**: For parsers, serializers, schedulers, or state machines, test invariants across generated/edge inputs (`Hypothesis`, `fast-check`, `proptest`).
- **Differential Parity**: For refactors and migrations, feed identical inputs into old vs. new paths and assert output parity.
- **Fault / Chaos Hardening**: For stateful or concurrent services, verify loud failure and recovery under timeout/drop faults.

### Gate 3: Risk-Tiered Adversarial Review (`LOW` / `MEDIUM` / `HIGH`)
Route review depth by blast radius (`verify-floor.sh` prints `[risk=LOW|MEDIUM|HIGH]`; see [references/review-checklist.md](references/review-checklist.md)):
- **`LOW` (`<=3` leaf/doc/test files, reversible)**: Single-pass checklist audit; skip multi-agent overhead.
- **`MEDIUM` / `HIGH` (`>=4` files, `src/` contracts, auth, billing, schemas, hooks, migrations)**: Spawn isolated read-only `adversarial-reviewer` at **high/max effort**, passing **only** the original spec, `git diff <base>...HEAD`, and Gate 1–2 output *(omit author rationale)*. Fix `BLOCKER`s (max 2–3 rounds) and re-run Gate 1 after the final edit.

### Gate 4 & 5: Runtime Legibility, `kgflow` Provenance & Honest Stamp
- Exercise real CLI/server entrypoints or DOM/console/code-driven visuals when runtime behavior or layout changed.
- If `kg_*` tools are active: run `kg_ingest(paths=[...])` and `kg_verify(final_summary)` (`passed: true`, `hallucination_risk < 0.35`).
- Report an honest **Verification Stamp** (`verified_by: e2e | property | differential | unit | none`) with exact commands and pass counts.

## Gotchas
- **Post-review tweak trap**: Editing 2 lines after review without re-running Gate 1 is the #1 source of shipped regressions.
- **Grading with a mutated rubric**: Always treat changes to tests, linters, or `CONSTRAINTS.md` as `HIGH`-risk items requiring explicit human scrutiny.
