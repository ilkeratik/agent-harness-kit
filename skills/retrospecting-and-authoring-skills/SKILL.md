---
name: retrospecting-and-authoring-skills
description: Use after recurring agent friction, failed runs, or when unhobbling, creating, refining, or pruning skills, rules, and harness hooks. Audits session traces, moves hard invariants from prose prompts to deterministic deny-rules and hooks, curates high-signal Gotchas, enforces cross-agent compatibility (Antigravity, Kilo Code, Open Agent Skills), and runs skill trigger/outcome evals.
---
# Retrospecting, Unhobbling & Authoring Skills

Best practices live in **your setup, not longer prompts**. Every repeated agent mistake or wasted token loop is a harness design problem: move hard boundaries into deterministic hooks/deny-rules, strip obsolete prompt crutches, and test skills like code.

## When to Use vs. Skip
- **Use when**: Sessions hit retries/churn, prompts or `AGENTS.md`/`CLAUDE.md` accumulated bloat, a model upgrade made old crutches counterproductive (**unhobbling**), or you are authoring/pruning skills and hooks.
- **When NOT to use**: One-off typos, project-specific bugs belonging in a unit test, or `.kgflow/` repos where lessons stage via `kg_learn(action="record" -> "propose")` (`kgflow boost apply`).

## Gated Retro, Unhobbling & Authoring Loop
```markdown
Retro & Skill Authoring Progress:
- [ ] Gate 1: Trace & Prompt Audit (run triage-traces.py; isolate friction + legacy crutches)
- [ ] Gate 2: Setup-Over-Prompts Ladder (deny-rules & hooks -> skill Gotchas -> lean repo map)
- [ ] Gate 3: Author or Unhobble (lean SKILL.md <=100 lines, Gotchas focus, cross-agent portable)
- [ ] Gate 4: Skill Eval & Sleep-Time GC (trigger separation, A/B cost check, consolidate stale lessons)
```

### Gate 1: Trace & Unhobbling Audit (Data Over Intuition)
Run `python3 scripts/triage-traces.py <transcript.jsonl>` (and `kg_learn(action="audit")` if `kgflow` is active) to detect:
1. **Missing sensor / deterministic guardrail**: Edit churn (`>=3` edits/file), repeated failing commands, or unverified stops.
2. **Legacy Harness Shackles (*Unhobbling* 9 Anti-Patterns)**: Redundant re-read/verification rituals (+23% cost), per-tool-call secondary reviewers (+89% cost), forced `<thinking>` scaffolds, mandatory subagent delegation on small tasks (+55% cost), undersized panic budgets / "no clock" blindness, or `IMPORTANT`/`CRITICAL` booster spam (+11% cost).

### Gate 2: Setup-Over-Prompts Promotion Ladder
Choose the **topmost** deterministic layer (see [references/skill-eval-and-harness-ladder.md](references/skill-eval-and-harness-ladder.md)):
1. **Deny Rules & Lifecycle Hooks (0 tokens, 100% enforcement)**: *If it must happen every time without exception, it does not belong as prose in `AGENTS.md`/`CLAUDE.md`.* Use `PreToolUse` deny-rules, `Stop` verification hooks (`stop-verify-gate.sh` / exit-code-2 pattern), `scripts/verify-floor.sh`, or custom linters.
2. **On-Demand Skill with Living `## Gotchas`**: Reusable workflow in `.agents/skills/<name>/SKILL.md` focused on **Gotchas**—where default model priors diverge from repo reality—not generic textbook advice.
3. **Lean Repo Map & Consolidated Memory**: Keep `AGENTS.md` / `CLAUDE.md` `<= ~100` lines (strip discoverable directory trees and frantic warnings). Periodically run sleep-time consolidation ("Dreaming": `kg_learn(action="consolidate")` or prune `.agents/lessons.md` `<=30` entries).

### Gate 3: Cross-Agent Skill Standards (Antigravity + Kilo Code + Open Standard)
- **Strict Frontmatter**: Only `name` (kebab-case matching folder) and `description` (`<=1024` chars stating *what* it does and *when* to trigger—sole routing signal in shared skill pools).
- **Lean `SKILL.md` (`<=100` lines), Fat `references/` & `scripts/`**: Specify *intent + invariants + Done-When + fast-path escape hatch*, never rigid step-by-step micromanagement.

### Gate 4: Skill Eval & Model-Upgrade GC
1. **Trigger Separation**: Verify positive + near-miss negative prompts in `evals/trigger-eval-cases.json` (`python3 scripts/validate-harness.py`).
2. **A/B Cost vs. Lift**: Keep a rule/skill only while it measurably reduces failures without inflating turns/tokens; log cuts in `evals/rejected-proposals.md`.

## Gotchas
- **Shouting in Markdown**: Adding `CRITICAL: MUST ALWAYS` to `AGENTS.md` taxes every turn by ~11% while still failing probabilistically—write a 5-line check in `verify-floor.sh` or `write-scope-fence.sh` instead.
