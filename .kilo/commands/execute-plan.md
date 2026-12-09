---
description: Execute PLAN.md end-to-end with PlanFence derivation checks, fresh subagents per slice, and two-stage adversarial verification (Reasoning Sandwich: high)
agent: code
variant: high
---
Execute `PLAN.md` end-to-end by loading and following the `orchestrating-agentic-workflows` skill:

1. **PlanFence & Feasibility Check**: Read `PLAN.md` (and `docs/GLOSSARY.md` / `CONSTRAINTS.md` if present). Verify required test/build tools exist and check `Derivation Frontier` (`Base Commit` + `Spec / Schema Inputs`) against current `HEAD`—if inputs changed since planning, replan affected slices once before editing.
2. **Wave Dispatch**: For each ready `[ ]` slice in dependency order:
   - Dispatch `@slice-implementer` (via Task tool) with a clean handoff packet (`Goal & Contract`, `Owned Files`, `Domain Terms`, `Dead Ends`, `Red → Green Check`). Run slices in parallel **only** when `Owned Files` do not overlap.
   - Verify `bash scripts/verify-floor.sh` + the slice's `Red → Green Check`, run `@adversarial-reviewer` on high-risk slices, create an atomic checkpoint commit, and check off `[x]` in `PLAN.md`.
   - Log reversible rulings in `PLAN.md` and keep moving; pause only on the 4 hard-stop conditions (irreversible/destructive ops, security/auth boundary extensions, external side effects outside the branch, or 3-strike plan falsification).
3. **Whole-Branch Closure**: Load `verifying-and-reviewing`, run `@adversarial-reviewer` across the full branch diff against base, run the full test suite, and present a concise completion summary.
