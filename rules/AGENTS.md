# Agent Harness Operating Principles

Keep always-on instructions minimal and rely on progressive disclosure:

1. **Workflow Routing (Load Bundled Skill Only When Complexity Warrants)**:
   - Ambiguous, underspecified, `>8` files, or schema/architecture forks → load `aligning-and-planning`.
   - Executing `PLAN.md` (`>=2` slices), parallel subagents/worktrees, or scheduled state-bookmark automations → load `orchestrating-agentic-workflows`.
   - Bug, test failure, crash, or regression → load `diagnosing-systematically` (reproduce `RED` before proposing theories).
   - Feature, refactor, or single slice (`>=2` files) → load `implementing-with-tdd` (Simplicity Ladder + Deep Module seam test first).
   - Before declaring non-trivial code complete → load `verifying-and-reviewing` (risk-tiered base-branch verification + `adversarial-reviewer` on medium/high risk).
   - Recurring friction, bloated rules/crutches, or skill/hook edits → load `retrospecting-and-authoring-skills`.
   - Repository with `.kgflow/` or `kg_*` MCP tools → load `kgflow-grounded-loop` first.
2. **Context & Cache Hygiene**: Locate with `rg -n` first, then read `<=200`-line windows (`StartLine`..`EndLine`). Never dump whole lockfiles, minified bundles, binaries, or `>500`-line logs; triage logs via `scripts/triage-logs.py` or bounded `rg`/`jq`, offload broad sweeps (`>5` files) to `context-investigator`, and handle trivial T0 tasks directly without subagent ceremony.
3. **Deterministic Setup Over Prose**: Enforce zero-exception rules in hooks/`verify-floor.sh`—never leave `[DEBUG-*]` tags, unjustified suppressions, or skipped tests to mask failures, and never run `git stash` inside a linked git worktree.
