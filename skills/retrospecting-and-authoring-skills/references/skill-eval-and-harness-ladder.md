# Harness Promotion Ladder & Skill Eval Playbook

Distilled from Dec 2026 harness engineering benchmarks (Anthropic *Unhobbling Agent Harnesses*, *Rethinking Claude Code Best Practices*, *How We Use Skills*, *Dreaming* Memory Consolidation, OpenAI Harness Engineering, LangChain Trace Analyzer, ETH Zurich `Evaluating AGENTS.md`).

## 1. Setup Over Prompts: Where Does a Rule Belong?

| Layer | Mechanism | Token Cost | Reliability | Use When |
| :--- | :--- | :--- | :--- | :--- |
| **L1: Deny Rules & Hooks** | `PreToolUse` deny-rules, `Stop` gate (`stop-verify-gate.sh` / exit-code-2), `verify-floor.sh`, custom linter | **0 tokens** until violated | **100%** | Zero-exception rules: destructive ops, vault/secret boundaries, `[DEBUG-` / `.skip` cleanup, pre-completion verification, loop circuit breakers. |
| **L2: On-Demand Skill (`## Gotchas`)** | `.agents/skills/<name>/SKILL.md` + `references/` + `scripts/` | Only `name` + `description` at startup | High when triggered | Repeatable workflows & accumulated repo **Gotchas** (where default model priors diverge from reality). |
| **L3: Repo Knowledge & Consolidated Memory** | `docs/GLOSSARY.md`, `CONSTRAINTS.md`, `kgflow` lessons (`kgflow consolidate`) | **0 tokens** until retrieved JIT | Medium–High | Domain vocabulary, 5-line ADRs, schemas, deduplicated/freshness-checked episodic lessons. |
| **L4: Always-On Map** | Root `AGENTS.md` / `CLAUDE.md` (≤ ~100 lines) | Paid on **every** turn | Degrades with length | Non-discoverable legacy quirks, validation command menu, pointers to `docs/` and skills. |

## 2. The 9 "Unhobbling" Anti-Patterns to Strip Out (Anthropic Dec 2026 Benchmarks)
1. **Redundant Verification Rituals (+23% cost, 0 lift)**: Prose begging the agent to re-read/re-lookup the exact same record twice—replace with one deterministic post-edit check.
2. **Per-Tool-Call Secondary Reviewers (+89% cost, 0 lift)**: Running an evaluator LLM on every tool call—review proportionally at slice/branch boundaries instead.
3. **Forced `<thinking>` Narration Scaffolds**: Conflicts with native extended thinking on Opus 5.5/5.6 & Fable 5.2.
4. **Rigid Chronological Micromanagement**: Over-prescribing sub-steps blocks shorter valid paths—specify *intent + invariants + Done-When + escape hatch*.
5. **Mandatory Subagent Delegation on Small Tasks (+55% cost)**: Spawning specialist subagents for 1–2 file lookups duplicates context reads.
6. **Overly Narrow Micro-Tools**: Prefer broad, composable tools (e.g., 5 consolidated MCP tools + terminal/code execution) over 20 single-purpose wrappers.
7. **Undersized Panic Budgets**: Unannounced tight token ceilings (e.g., 6k tokens) tank late-task resolution (100% → 41%); set realistic budgets.
8. **The "No Clock" Problem**: Hiding budget/progress/source-health telemetry leaves long-horizon runs blind; surface accurate non-alarmist telemetry.
9. **Uncalibrated Uppercase Booster Spam (+11% cost, 0 lift)**: `IMPORTANT` / `CRITICAL` / `MUST ALWAYS` inflation—use API/command `effort` (`low`→`max`) and L1 hooks instead.

## 3. Cross-Agent Path Compatibility (Antigravity + Kilo Code + Open Standard)
- **Canonical Skills Directory**: `.agents/skills/<skill-name>/SKILL.md` (loaded by default by **both** Antigravity and Kilo Code, plus Claude Code / Codex compatibility).
- **Global Skills**: `~/.gemini/skills/` (Antigravity) and `~/.agents/skills/` or `~/.kilocode/skills/` (Kilo Code). Symlink or sync from one canonical source to avoid drift.
- **Always-On Root Map**: `AGENTS.md` at repository root (read natively by both Antigravity and Kilo Code).
- **Deterministic Hooks**:
  - Universal (Antigravity + Kilo Code + CI): `scripts/verify-floor.sh` + Git `pre-commit` hook.
  - Antigravity Runtime Lifecycle: `.agents/hooks.json` (`PreToolUse`, `PostToolUse`, `Stop`).

## 4. Minimal Skill Eval Protocol
Run this lightweight check whenever authoring or editing a skill:
1. **Trigger Precision & Recall**:
   - Write 3 prompts that *should* activate the skill and 3 adjacent prompts that *should not*.
   - Check whether `description` cleanly separates them without colliding with existing skills.
2. **A/B Bloat Check**:
   - Compare a representative task *with* vs. *without* the skill.
   - Keep the skill only if it catches real failures or improves architecture without adding excessive turns/tokens.
3. **Sunset Audit (Model-Upgrade GC)**:
   - On each major model upgrade, review skills for rigid step-by-step micromanagement written to patch old model flaws. Simplify to *intent + invariants + escape hatch*, or delete.
