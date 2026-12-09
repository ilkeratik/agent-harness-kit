# Harness Promotion Ladder & Skill Eval Playbook

Distilled from 2026 harness engineering benchmarks (OpenAI, Anthropic Skill Evals, LangChain Trace Analyzer / Meta-Harness, Martin Fowler Guides & Sensors, ETH Zurich `Evaluating AGENTS.md`).

## 1. Where Should a New Rule Live?

| Layer | Mechanism | Token Cost | Reliability | Use When |
| :--- | :--- | :--- | :--- | :--- |
| **L1: Deterministic Sensor** | Linter (with fix-hint error msg), structural test, `verify-floor.sh`, Git hook, `.agents/hooks.json` | **0 tokens** until violated | **100%** | Formatting, layer boundaries, banned APIs, `[DEBUG-` cleanup, pre-completion test gates, edit-loop circuit breakers. |
| **L2: On-Demand Skill** | `.agents/skills/<name>/SKILL.md` + `references/` + `scripts/` | Only `name` + `description` at startup | High when triggered | Repeatable multi-step workflows (planning, debugging, TDD, adversarial review, release runbooks). |
| **L3: Repo Knowledge Base** | `docs/GLOSSARY.md`, `docs/design-docs/`, `CONSTRAINTS.md` | **0 tokens** until read JIT | Medium–High | Domain terms, ADRs, invariants, schemas, non-obvious architecture rationale. |
| **L4: Always-On Map** | Root `AGENTS.md` (≤ ~100 lines) | Paid on **every** turn | Degrades with length | Table of contents, discoverable validation command menu, pointers to `docs/` and skills. |

## 2. Cross-Agent Path Compatibility (Antigravity + Kilo Code + Open Standard)
- **Canonical Skills Directory**: `.agents/skills/<skill-name>/SKILL.md` (loaded by default by **both** Antigravity and Kilo Code, plus Claude Code / Codex compatibility).
- **Global Skills**: `~/.gemini/skills/` (Antigravity) and `~/.agents/skills/` or `~/.kilocode/skills/` (Kilo Code). Symlink or sync from one canonical source to avoid drift.
- **Always-On Root Map**: `AGENTS.md` at repository root (read natively by both Antigravity and Kilo Code).
- **Deterministic Hooks**:
  - Universal (Antigravity + Kilo Code + CI): `scripts/verify-floor.sh` + Git `pre-commit` hook.
  - Antigravity Runtime Lifecycle: `.agents/hooks.json` (`PreToolUse`, `PostToolUse`, `Stop`).

## 3. Minimal Skill Eval Protocol
Run this lightweight check whenever authoring or editing a skill:
1. **Trigger Precision & Recall**:
   - Write 3 prompts that *should* activate the skill and 3 adjacent prompts that *should not*.
   - Check whether `description` cleanly separates them without colliding with existing skills.
2. **A/B Bloat Check**:
   - Compare a representative task *with* vs. *without* the skill.
   - Keep the skill only if it catches real failures or improves architecture without adding excessive turns/tokens.
3. **Sunset Audit (Model-Upgrade GC)**:
   - On each major model upgrade, review skills for rigid step-by-step micromanagement written to patch old model flaws. Simplify to *intent + invariants + escape hatch*, or delete.
