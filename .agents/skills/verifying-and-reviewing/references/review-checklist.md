# Two-Axis Adversarial Review Checklist

Give this checklist to a fresh-context, read-only reviewer alongside only the **user spec**, **`git diff`**, and **test output**.

## Axis 1: Behaviour & Correctness (Does it actually fulfill the spec?)
- **Spec Coverage**: Every requirement and explicit non-goal from the prompt / `PLAN.md` is satisfied (no silent omissions, no unrequested scope creep).
- **Edge & Failure Paths**: Empty inputs, boundary values, null/undefined, retries/timeouts, concurrency, and error propagation behave explicitly—never swallowed silently.
- **Test Integrity**: Tests exercise the **public seam** with real assertions (not mock call-counts or tautologies that pass even if the feature is broken).
- **Blast Radius**: All callers, types, schemas, migrations, and fixtures affected by signature or contract changes are updated in the same diff.

## Axis 2: Architecture & Maintainability (Will this age well?)
- **Deep Modules, Not Shallow Wrappers**: No 1-caller pass-through helpers, speculative abstractions, or `utils/` dumping grounds.
- **Trust Boundaries**: External inputs (HTTP, CLI, env, files, third-party APIs) are validated/parsed at the boundary; secrets/PII are never logged.
- **Zero Debt Smuggling**: No unrequested `@ts-ignore`, `eslint-disable`, `# noqa`, commented-out code, or leftover `[DEBUG-*]` tags. Any deliberate shortcut carries `// shortcut: <limit> — upgrade when <trigger>`.
- **Domain Vocabulary**: Names match `docs/GLOSSARY.md` and repository conventions.

## Output Format for Reviewer
Return findings grouped strictly by severity:
- **BLOCKER** (`file:line`): Correctness bug, broken contract, security/trust-boundary flaw, or missing critical test. Must fix before merge.
- **WARNING** (`file:line`): Maintainability smell, shallow wrapper, or minor edge case. Fix if cheap; otherwise log.
- **VERDICT**: `APPROVE` (zero blockers) or `REQUEST_CHANGES` (list blockers).
