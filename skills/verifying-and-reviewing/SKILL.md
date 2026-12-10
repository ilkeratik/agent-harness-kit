---
name: verifying-and-reviewing
description: Use before declaring any non-trivial code change, bug fix, or PR complete. Runs two-axis verification (spec/behavior compliance + architecture/maintainability), spawns a fresh-context adversarial reviewer in a bounded fix loop, checks runtime/visual legibility, and enforces deterministic floor checks.
---
# Verifying and Reviewing

Never trust the same context window that wrote the code to be its sole judge. Close the loop against the **original specification**, deterministic checks, and an unbiased reviewer before claiming "done."

## When to Use vs. Skip
- **Use when**: Completing a feature, refactor, bug fix, `PLAN.md` milestone, or any change touching `>=2` files, public contracts, auth/billing, or UI.
- **When NOT to use**: Single-line typo/comment fixes or pure read-only research.

## Gated Verification Loop
```markdown
Verification & Review Progress:
- [ ] Gate 1: Computational Floor (tests, typecheck, lint, verify-floor.sh, zero [DEBUG-] tags)
- [ ] Gate 2: Spec & Behaviour Harness (diff vs. original user prompt + revert-to-red/mutation check)
- [ ] Gate 3: Fresh-Context Adversarial Review (isolated reviewer; max 2–3 fix rounds)
- [ ] Gate 4: Runtime / Visual Legibility (CLI/API → DOM/a11y → screenshot when runtime/UI matters)
- [ ] Gate 5: Provenance & Closure (kg_ingest + kg_verify if kgflow active; update PLAN.md)
```

### Gate 1: Computational Floor (Deterministic First)
Run the repo's fastest deterministic sensors before spending reasoning tokens:
1. Run `bash scripts/verify-floor.sh` if present; otherwise run the repo's typecheck, linter, and targeted + neighboring test suite.
2. Confirm zero leftover diagnostic tags (`rg "\[DEBUG-"`), zero newly introduced lint/type suppressions (`@ts-ignore`, `eslint-disable`, `# noqa` without justification), and clean `git diff --stat` matching task scope.

### Gate 2: Spec & Behaviour Harness (Compare Against Spec, Not Own Code)
1. Re-read the **original user request** and `PLAN.md` acceptance criteria line-by-line. Verify every requirement and edge case is backed by an executed check—not by visually re-reading your own code.
2. **Test-Quality Check (Anti-Tautology)**: For critical behavioral logic, confirm tests cross the public seam and would actually go `RED` if the core behavior were broken (mentally or via a quick revert/mutation check).

### Gate 3: Proportional Adversarial Review (Bounded Loop)
Scale review cost to blast radius (`gstack-evals` finding: multi-agent review adds +22.6 pts on complex bugs, while single-pass avoids 8x token overhead on small diffs):
- **Small / Low-Risk Diffs (`<=3` files, single module)**: Run one strict single-pass audit against [references/review-checklist.md](references/review-checklist.md).
- **Multi-Slice, `>=4` Files, or High-Risk (auth, billing, schemas, concurrency)**: Spawn the isolated, read-only `adversarial-reviewer` subagent using a **high-reasoning model tier**, passing **only** the original spec / `PLAN.md` criteria, `git diff`, and Gate 1 test output *(omit author rationale to prevent confirmation bias)*.

Audit two axes: **Axis 1 (Behaviour & Correctness)** and **Axis 2 (Architecture & Maintainability)**.
**Loop Cap**: Fix `BLOCKER` findings and re-run Gate 1. Cap at **2–3 rounds**; escalate remaining tradeoffs to the user.

### Gate 4: Runtime & Visual Legibility (When Applicable)
Unit tests alone miss broken layouts, startup crashes, and runtime log noise. Escalate only as high as needed:
1. **Backend / CLI**: Run the real entrypoint/command, inspect exit code, latency, and structured logs.
2. **Web / UI**: Inspect DOM/accessibility tree and console errors first; capture targeted screenshots only when layout/visual styling matters.

### Gate 5: Provenance & Closure
- If `kg_*` tools are active: run `kg_ingest(paths=[...changed files])` and `kg_verify(final_summary)` (target `passed: true`, `hallucination_risk < 0.35`, zero stale span hashes).
- Check off completed slices in `PLAN.md` (or archive/remove per repo norm) and report exact commands run + observed pass counts.

## Anti-Rationalization Guards
| Excuse / Trap | Reality & Required Action |
| :--- | :--- |
| "I just read my diff and it looks clean" | Self-review in the author's context misses blind spots. Run deterministic checks + fresh-context review. |
| "The unit tests pass, so UI/runtime must work" | Mocks hide wiring and layout bugs. Run the lowest-cost runtime/legibility check that exercises the real path. |
| "One tiny follow-up tweak after review, no need to re-run tests" | Post-review tweaks cause classic regressions. Re-run Gate 1 after the final edit. |
