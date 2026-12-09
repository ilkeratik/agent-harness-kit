---
name: orchestrating-agentic-workflows
description: Use when executing multi-slice plans (PLAN.md), coordinating parallel subagents or git worktrees, running autonomous long-horizon tasks, or finishing a feature branch/PR. Enforces fresh-subagent-per-slice dispatch, PlanFence derivation-currency checks, non-overlapping file ownership, bounded rulings vs. 4-condition hard stops, and two-stage per-slice + whole-branch verification.
---
# Orchestrating Agentic Workflows

Keep the primary session's context clean for coordination. Execute multi-slice work by dispatching **fresh, scoped subagents** (or isolated worktrees) against a disk-backed `PLAN.md`, validating input currency before every slice, and closing each slice + the whole branch with independent verification.

## When to Use vs. Skip
- **Use when**: Executing a `PLAN.md` with `>=2` slices, coordinating parallel subagents/swarms/worktrees, running autonomous multi-step goals, or integrating & shipping a multi-commit branch.
- **When NOT to use**: Single-slice T0/T1 tasks (`<=3` files) that fit cleanly in one context window—use `implementing-with-tdd` or `diagnosing-systematically` directly.

## Gated Orchestration Loop
```markdown
Agentic Workflow Progress:
- [ ] Phase 1: Walking Skeleton & PlanFence Anchor (pin base_sha + spec_digest; commit shared contracts first)
- [ ] Phase 2: Wave Dispatch (fresh implementer per slice; parallel ONLY on disjoint Owned Files)
- [ ] Phase 3: Per-Slice Two-Stage Gate (deterministic floor + fresh spec/quality check + atomic commit)
- [ ] Phase 4: Whole-Branch Verification & Clean Integration (full suite, adversarial review, merge/PR, archive PLAN.md)
```

### Phase 1: Walking Skeleton & Derivation-Currency Anchor (`PlanFence`)
1. **Feasibility Check First**: Verify required tools, credentials, test runners, and external dependencies exist *before* fanning out subagents. Stop immediately on missing hard prerequisites rather than burning tokens on unsolvable paths.
2. **Pin Derivation Frontier**: Ensure `PLAN.md` records `Base Commit` (`git rev-parse --short HEAD`) and `Inputs / Spec Digest` (hash or version of governing specs/schemas). Before starting any slice after a handoff or pause, compare `PLAN.md`'s recorded inputs against current `HEAD` and spec files—if upstream contracts or requirements moved, run **one targeted replan** of affected slices before editing ("Fresh Memory, Stale Plan" guard).
3. **Walking Skeleton Before Fan-Out**: When multiple slices share types, schemas, or module boundaries, land and test the shared contract skeleton in a single sequential slice *before* spawning parallel workers.

### Phase 2: Wave Dispatch & Isolation Rules
Choose the lightest isolation primitive that prevents collisions (see [references/subagent-handoff-and-worktrees.md](references/subagent-handoff-and-worktrees.md)):
- **Fresh Subagent per Slice**: Pass the implementer subagent **only** its slice spec from `PLAN.md`, `Owned Files`, `docs/GLOSSARY.md` terms, and `Dead Ends`—never dump the orchestrator's entire chat history.
- **Disjoint File Fence**: Run slices concurrently **only** when their `Owned Files` (and shared stateful resources like ports/DBs) are strictly disjoint. Sequential slices or overlapping files run one at a time.
- **Worktree Hygiene (When Using Git Worktrees)**: Never run `git stash` inside a worktree (stashes are shared across all worktrees and cross-contaminate agents—use WIP commits instead). Isolate ports and container names per worktree (`WORKTREE_PATH`-derived). Cap active parallel workers at **4–5** so review/merge cost never outstrips throughput.

### Phase 3: Autonomous Rulings vs. Hard Escalation Stops
Keep moving slice-to-slice without pausing for routine confirmation:
- **Reversible Ambiguities**: Make a sensible ruling following repo conventions, log a 1-line entry under `Auto-Decided Defaults & Resolved Forks` in `PLAN.md` (with rationale + blast radius if wrong), and continue.
- **Stop & Escalate ONLY on 4 Conditions**:
  1. Irreversible or destructive data/infra operations.
  2. Security, auth, billing, or credential boundary changes not covered by the approved plan.
  3. External side effects outside the workspace/branch (pushing, merging to protected branches, publishing, messaging external systems) unless explicitly requested.
  4. Architecture/plan falsification (3-Strike Stop or contradictory requirements where every path is a guess).

### Phase 3b: Per-Slice Closure
After each implementer finishes:
1. Run `bash scripts/verify-floor.sh` + the slice's `Red → Green Check`.
2. Verify **spec compliance + code quality** (via a fast read-only reviewer subagent on high-risk slices).
3. Record an atomic, revertible checkpoint commit, mark `[x]` in `PLAN.md`, and append any failed attempts to `Dead Ends`.

### Phase 4: Whole-Branch Integration & Finish
Once all slices are `[x]`:
1. Run `verifying-and-reviewing` across the **entire branch diff against base** (`git diff <base>...HEAD`) to catch cross-slice regressions and seam mismatches.
2. When merging multiple completed worktrees, merge the most foundational branch first and rebase/merge base into remaining branches with explicit two-sided intent context.
3. Archive or clean up `PLAN.md` per repo norm and present a concise summary of slices landed, rulings logged, and verification outputs.

## Anti-Rationalization Guards
| Excuse / Trap | Reality & Required Action |
| :--- | :--- |
| "I'll run all 8 slices in my main chat to save subagent overhead" | Context rot degrades accuracy after 3–4 slices. Dispatch fresh subagents or fresh tabs reading `PLAN.md`. |
| "Two parallel agents only touch 1 shared file, I'll merge later" | Shared-file parallel edits cause silent semantic drops during conflict resolution. Serialize overlapping slices. |
| "Requirements changed slightly, I'll keep executing the old plan" | Fresh memory + stale plan = guaranteed rework. Re-validate `PLAN.md` derivation frontier and replan affected slices once. |
