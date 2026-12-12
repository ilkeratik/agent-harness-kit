---
name: retrospecting-and-authoring-skills
description: Use after recurring agent friction, failed runs, or when creating, refining, or pruning skills, rules, and harness hooks. Analyzes session traces, promotes fixes to the most deterministic layer first, enforces cross-agent compatibility (Antigravity, Kilo Code, Open Agent Skills), and runs skill trigger/outcome evals.
---
# Retrospecting and Authoring Skills

Every repeated agent mistake is a **harness bug**, not a reason to write a longer prompt. Promote lessons into the most deterministic, lowest-token layer possible—and test skills like code.

## When to Use vs. Skip
- **Use when**: A task hit avoidable retries/doom-loops, a new repeatable workflow emerged, a skill misfired or bloated context, or you are auditing/pruning rules after a model upgrade.
- **When NOT to use**: One-off typos, project-specific bug fixes that belong in a unit test, or `kgflow`-enabled repos where you should stage via `kg_record_lesson` → `kg_propose_boost` instead of directly editing skills.

## Gated Retro & Authoring Loop
```markdown
Retro & Skill Authoring Progress:
- [ ] Gate 1: Trace Audit (inspect transcript/diff/dead-ends; isolate root friction)
- [ ] Gate 2: Harness Promotion Ladder (pick deterministic sensor before prose)
- [ ] Gate 3: Author or Prune (lean SKILL.md + references/, cross-agent portable)
- [ ] Gate 4: Skill Eval & GC (test trigger precision, A/B overhead, prune stale rules)
```

### Gate 1: Trace Audit (Evidence Over Intuition)
Run `python3 scripts/triage-traces.py <transcript.jsonl>` first (or inspect `git log` / `PLAN.md` Dead Ends) to deterministically surface edit-churn hotspots, repeated failing commands, hook denials, and context floods, then classify *why* the agent struggled:
1. **Missing visibility/sensor** (couldn't see lint, types, runtime logs, or UI).
2. **Missing deterministic guardrail** (stopped without verifying, edited protected file, looped on same edit/command).
3. **Missing repeatable procedure** (multi-step domain workflow pasted repeatedly).
4. **Prompt bloat / stale rule** (contradictory or model-obsolete instructions causing busywork).

### Gate 2: Harness Promotion Ladder (Highest Leverage First)
Always choose the **topmost** layer that solves the issue (see [references/skill-eval-and-harness-ladder.md](references/skill-eval-and-harness-ladder.md)):
1. **Computational Sensor / Hook (0 prompt tokens, 100% deterministic)**: Custom linter with an LLM-remediation error message, structural/arch test, `scripts/verify-floor.sh`, Git hook, or `.agents/hooks.json` (`PreToolUse`/`PostToolUse`/`Stop`).
2. **On-Demand Skill (progressive disclosure)**: Reusable multi-step workflow or domain playbook in `.agents/skills/<name>/SKILL.md` (discovered by default by both Antigravity and Kilo Code).
3. **Repo Knowledge Base & Episodic Memory (`AGENTS.md` / `docs/` / `.agents/lessons.md`)**: Keep root `AGENTS.md` ≤ ~100 lines (table of contents + validation menu + links to `docs/`). In non-`kgflow` repos, persist reusable cross-session pitfalls in `.agents/lessons.md` (capped at ≤ 30 entries with `last_verified` date/SHA; prune stale entries).

*(In `kgflow`-enabled repos: record verified insights with `kg_record_lesson` → `kg_propose_boost` and let the human apply via `kgflow boost apply <id>`.)*

### Gate 3: Cross-Agent Skill Authoring Standards (Antigravity + Kilo Code + Open Standard)
When writing or updating a skill:
- **Strict Frontmatter**: Only standard keys (`name`: lowercase/hyphens, ≤ 64 chars, matches folder name; `description`: ≤ 1024 chars, explicitly stating *what* it does and *when* to trigger). Kilo Code loads all skills into a shared pool—your `description` is the sole trigger signal.
- **Lean `SKILL.md`, Fat `references/`**: Keep `SKILL.md` under ~100–120 lines; move templates, checklists, and deep examples into `references/` and deterministic helpers into `scripts/`.
- **Tool-Agnostic Wording**: Never hardcode single-IDE tool names as the only path; phrase capabilities generically (e.g., *"spawn an isolated read-only reviewer subagent"* rather than locking to one harness's tool name).
- **Intent + Decision Procedure + Escape Hatch**: State *why* a gate exists and when to skip it so small tasks never pay ceremony tax.

### Gate 4: Skill Eval & Entropy Garbage Collection
Before keeping any new/edited skill:
1. **Trigger Check**: Test 3–5 positive prompts (must trigger) and 3–5 near-miss negative prompts (must NOT trigger) against the `description`.
2. **Value vs. Bloat Check**: Confirm the skill measurably reduces failures without adding unnecessary steps or token bloat compared to a baseline run.
3. **Model-Upgrade GC**: Periodically delete rigid workarounds written for older models that now slow down or fight stronger models.

## Anti-Rationalization Guards
| Excuse / Trap | Reality & Required Action |
| :--- | :--- |
| "I'll just add another paragraph to `AGENTS.md`" | Bloated always-on rules cut success rates and raise cost ~20%. Promote to a linter/hook or on-demand skill. |
| "I'll create a new skill for every small convention" | Overlapping skills degrade trigger accuracy. Keep the skill suite small, orthogonal, and non-overlapping. |
| "The skill sounds good on paper, ship it" | Untested descriptions misfire or never load. Verify trigger boundaries and check for bloat. |
