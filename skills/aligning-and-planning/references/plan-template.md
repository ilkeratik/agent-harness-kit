# Disk-Backed `PLAN.md` Template

Write `PLAN.md` at the repo root (or `.agents/state/PLAN.md` if gitignored). Re-read and check off slices on disk after each commit so any fresh session or subagent can resume cold.

```markdown
# Plan: <Concise Goal Title>

## Goal & Why (Goal Ancestry)
- **User Outcome**: <1–2 sentences on what changes for the user/caller and why>
- **Non-Goals / Skipped**: <Explicit YAGNI cuts agreed during alignment>
- **Constraints & Blast Radius**: <1-way vs 2-way door, migrations, auth/perf invariants> | **Risk Tier**: `<LOW | MEDIUM | HIGH>`
- **Front-Loaded Setup**: <Required runners, sandbox/deny-rule permissions, stable model/effort tier for prompt-cache consistency>
- **Derivation Frontier (PlanFence)**: `Base Commit`: `<git rev-parse --short HEAD>` | `Spec / Schema Inputs`: `<files or version digest>` *(re-check before slice dispatch; replan once if inputs moved)*

## Auto-Decided Defaults & Resolved Forks
- <Decision 1> — *Rationale*: <1 line>
- <Decision 2> — *Rationale*: <1 line>

## Slice DAG (Vertical Tracer Bullets)
<!-- Parallel subagents may run ready slices ONLY when Owned Files do not overlap. -->

### [ ] Slice 1: <End-to-end thin slice name>
- **Depends on**: none
- **Owned Files**: `src/...`, `tests/...`
- **Seam & Contract**: <Input/output types, invariants, error cases>
- **Done When (`Red → Green Check`)**: `pnpm vitest run tests/...` + <observable completion criterion>
- **Status / Notes**: pending

### [ ] Slice 2: <Next slice>
- **Depends on**: Slice 1
- **Owned Files**: `src/...`, `tests/...`
- **Seam & Contract**: <...>
- **Done When (`Red → Green Check`)**: `<exact command>` + <observable completion criterion>
- **Status / Notes**: pending

## Dead Ends (Do Not Retry)
<!-- Record reverted or rejected approaches in 1 line so post-compaction / subagent runs never repeat them. -->
- *(none yet)*

## Final Completion Gate
- [ ] All slice checks green + full typecheck/test suite green
- [ ] `bash scripts/verify-floor.sh` passes (or repo lint/typecheck/test floor; zero suppressions, zero `[DEBUG-` tags)
- [ ] Two-axis `verifying-and-reviewing` complete (fresh-context adversarial review); `PLAN.md` archived or deleted per repo norm
```
