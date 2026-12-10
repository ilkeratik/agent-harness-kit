---
name: kgflow-grounded-loop
description: Use when planning, implementing, debugging, reviewing, or answering questions in a kgflow-enabled repository. Grounded, hallucination-free workflow backed by the local kgflow hybrid knowledge graph (Pandoc AST + code AST + rules/skills + git + verified lessons in Neo4j) to optimize context tokens, verify citations, trace blast radius, and stage gated skill boosts.
---
# kgflow Grounded Loop

Composes underneath `aligning-and-planning`, `orchestrating-agentic-workflows`, `diagnosing-systematically`, `implementing-with-tdd`, `verifying-and-reviewing`, and `retrospecting-and-authoring-skills`: **kgflow** provides the token-budgeted project graph, provenance verifier, and gated skill-boosting memory.

## When to Use vs. Skip
- **Use when**: Working in a repository with `kg_*` MCP tools or `.kgflow/` configured—before reading files, editing public symbols, finalizing plans/summaries, or recording reusable lessons.
- **When NOT to use**: Repositories without `kgflow` / `kg_*` tools available (fall back cleanly to `rg` + targeted file reads in `AGENTS.md`), or pure prose edits with no code/doc graph dependency.

## 1. ORIENT (One Call, Not Twenty File Reads)
- Call `kg_context(task, token_budget=3200)` first → returns `CONSTRAINTS.md`, `docs/GLOSSARY.md`, active rules & verified lessons, relevant symbols/doc sections (full), 1–2 hop neighbor signatures, and blast radius.
- Gaps only: `kg_symbol(name)` for exact source + callers/callees, `kg_search(query, types=[...])` for discovery.
- Read raw files only for lines you are about to edit.

## 2. PLAN / DIAGNOSE with Provenance
- Cite `[ref: <node_id>]` verbatim from tool output for claims about existing code, docs, rules, or history (and pair `[OBSERVED <file:line>]` in diagnostic evidence ledgers).
- Unknown? State `[UNKNOWN — searched <scope>]` or `NOT IN CONTEXT` and look it up—never guess.
- Run `kg_verify(plan)` (or `kg_verify(PLAN.md)`) and fix every `error` (invalid citation, missing file, hallucinated symbol, rule violation) before editing.

## 3. ACT Safely
- Before editing a public symbol: call `kg_impact(symbol)` to map transitive dependents.
- Follow `implementing-with-tdd` (RED → GREEN → REFACTOR) or `diagnosing-systematically` (RED oracle → root-cause fix).
- After editing: call `kg_ingest(paths=[...changed files])` (fast, incremental) so the graph stays synchronized.

## 4. CHECK
- Run `kg_verify(final_summary)` alongside tests / `scripts/verify-floor.sh`; target `passed: true`, `hallucination_risk < 0.35`, zero leftover `[DEBUG-*]` tags, and zero `stale_span_hash` warnings.

## 5. LEARN (Gated Skill & Instruction Boosting)
- When a task reveals a non-obvious, reusable project insight (pitfall, invariant, hidden coupling) backed by real graph nodes:
  1. `kg_record_lesson(task_summary, insight, evidence_refs=[node_ids], anti_pattern=...)`
  2. `kg_propose_boost(lesson_id)` → stages a reviewable unified diff in `.kgflow/staging/`.
- Report the `proposal_id` to the user; humans apply with `kgflow boost apply <id>`. **Never directly edit skills for learned insights in a kgflow-enabled repo.**