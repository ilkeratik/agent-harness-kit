# Agent Harness Operating Principles

Keep always-on instructions minimal and rely on progressive disclosure:

1. **Workflow Routing (Load Bundled Skill Before Acting)**:
   - Ambiguous, underspecified, `>8` files, or schema/architecture forks → load `aligning-and-planning`.
   - Executing a `PLAN.md` (`>=2` slices) or coordinating subagents/worktrees → load `orchestrating-agentic-workflows`.
   - Bug, test failure, crash, or regression → load `diagnosing-systematically` (reproduce `RED` before proposing theories).
   - Feature, refactor, or single slice → load `implementing-with-tdd` (Simplicity Ladder + Deep Module seam test first).
   - Before declaring non-trivial code complete → load `verifying-and-reviewing` and delegate an unbiased diff audit to `adversarial-reviewer`.
   - Recurring agent friction or harness/skill authoring → load `retrospecting-and-authoring-skills`.
   - Repository with `.kgflow/` or `kg_*` MCP tools → load `kgflow-grounded-loop` first.
2. **Context Hygiene (Never Flood Context)**: Locate with `rg -n` first, then read `<=200`-line windows (`StartLine`..`EndLine`). Never dump whole lockfiles, minified bundles, binaries, or `>500`-line logs (`cat`/unbounded `logs`); triage logs with `scripts/triage-logs.py` or bounded `rg`/`jq`, and offload broad multi-file/log/reverse-engineering sweeps to `context-investigator` (or `research`).
3. **Deterministic Hygiene**: Never leave `[DEBUG-*]` instrumentation or unjustified lint/type suppressions in diffs, and never run `git stash` inside a linked git worktree (use WIP commits).
