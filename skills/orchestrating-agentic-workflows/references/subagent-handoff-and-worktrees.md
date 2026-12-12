# Subagent Handoff Packet & Worktree Isolation Reference

Distilled from `obra/superpowers` v7 (`subagent-driven-development`), Kilo Code Agent Manager & Custom Subagents, OpenAI Harness Engineering, and *PlanFence* (*Fresh Memory, Stale Plans*, 2026).

## 1. Choosing the Right Execution Primitive

| Need | Antigravity Primitive | Kilo Code Primitive | Isolation Guarantees |
| :--- | :--- | :--- | :--- |
| Fast read-only codebase recon or blast-radius check | `research` subagent (read-only) | `@explore` built-in subagent | Separate context; read-only tools (always safe in parallel). |
| Focused slice implementation on current branch | `self` subagent (foreground/background) | `task` subagent (`general` or custom `.kilo/agents/`) | Separate context, **shared working directory** (serialize overlapping files!). |
| Unbiased adversarial diff review | Read-only `research` / reviewer subagent | `@adversarial-reviewer` (`.kilo/agents/adversarial-reviewer.md`) | Separate context, `edit: deny`; sees only spec + diff + test output. |
| Parallel branches / competing approaches / side quests | Separate branch or sequential slices (remote VM uses `inherit` workspace) | Agent Manager **Worktree Session** + `.kilo/setup-script` & `.kilo/run-script` | Full branch, directory, and terminal isolation; requires unique ports/containers. |

## 2. Minimal Subagent Handoff Packet (Static-First for Prompt Caching)
Never forward your entire conversation history to a worker subagent. Place **static, shared context first** (domain glossary, rubric, constraints) and **dynamic per-slice state at the tail** (slice contract, owned files, dead ends) so repeated subagent and review rounds hit prompt KV caches:

```markdown
## Shared Static Context (Cacheable Prefix)
- **Domain Terms**: <Relevant terms from docs/GLOSSARY.md>
- **Required Verification**:
  1. Write failing seam test (`RED`) -> implement minimal deep code (`GREEN`).
  2. Run slice test command and `bash scripts/verify-floor.sh`.
  3. Return: files changed, test output summary, and any reversible rulings or blockers.

## Dynamic Slice Assignment: <Slice ID & Name>
- **Plan Anchor**: `PLAN.md` @ Base `<sha>` | Spec Digest: `<digest/version>`
- **Goal & Contract**: <Exact behavior, input/output types, error semantics>
- **Owned Files (Write Scope Fence)**: `<file1>`, `<file2>`, `<test_file>` (DO NOT edit outside these paths)
- **Slice Test Command**: `<exact slice test command>`
- **Dead Ends (Do Not Retry)**: <1–3 bullets from PLAN.md Dead Ends>
```
*(When archiving `PLAN.md` in non-`kgflow` repos, promote any reusable `Dead Ends` to `.agents/lessons.md` with `last_verified` date/SHA so future sessions retain them.)*

## 3. PlanFence Derivation-Currency Check (30-Second Pre-Slice Gate)
Before executing a slice after any user follow-up, branch update, or subagent handoff:
1. Check if the user revised requirements or if `HEAD` modified files in the slice's dependency frontier (`git diff <plan_base_sha>..HEAD -- <dependency_paths>`).
2. **Match**: Execute slice as written.
3. **Mismatch**: Update `PLAN.md`'s affected slice contract **once** against the new head/requirement, update `Base Commit` / `Spec Digest`, and re-verify `Owned Files` before writing code.

## 4. Worktree & Multi-Agent Non-Negotiables
- **Zero `git stash`**: `.git/stash` is shared across all worktrees of a repo. Use `git commit -m "wip: ..."` instead.
- **Deterministic Per-Worktree Ports/Containers**: Derive `PORT` and `COMPOSE_PROJECT_NAME` from `WORKTREE_PATH` (see `.kilo/run-script`) so parallel dev servers and test DBs never collide on `localhost`.
- **Merge Order**: Merge the walking skeleton / foundational branch first, then pull base into sibling branches (`/update-from-base` or `git merge <base>`) with explicit intent statements for both sides before resolving conflicts.
