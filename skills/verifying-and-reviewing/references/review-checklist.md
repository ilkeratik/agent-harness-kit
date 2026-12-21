# Two-Axis Adversarial Review Checklist

Give this checklist to a fresh-context, read-only reviewer alongside only the **user spec**, **`git diff`**, and **test output**.

## Axis 1: Behaviour, Correctness & Verifier Honesty (Does it fulfill the spec honestly?)
- **Base-Branch Verifier Integrity**: The diff did NOT pass by skipping/deleting tests (`.skip`, `@pytest.mark.skip`), weakening assertions, or relaxing `verify-floor.sh` / `CONSTRAINTS.md` / hooks compared to the base branch.
- **Spec Coverage**: Every requirement, `Done When` criterion, and explicit non-goal from the prompt / `PLAN.md` is satisfied (no silent omissions, no unrequested scope creep).
- **Edge, Failure & Fail-Loud Paths**: Empty inputs, boundary values, retries/timeouts, concurrency, and degraded upstream sources fail loudly and explicitly—never swallowed silently.
- **Verification Pillar Fit**: Beyond mocked unit tests, changes are backed by **E2E journey checks**, **property-based invariants** (for parsers/state/algorithms), or **differential parity checks** (old vs. new on refactors/migrations) crossing the public seam.
- **Blast Radius**: All callers, types, schemas, migrations, and fixtures affected by signature or contract changes are updated in the same diff.

## Axis 2: Architecture, Security & Maintainability (Will this age well?)
- **Deep Modules, Not Shallow Wrappers**: No 1-caller pass-through helpers, speculative abstractions, or `utils/` dumping grounds.
- **Trust & Vault Boundaries**: External inputs (HTTP, CLI, env, files, untrusted issue/PR/doc text) are validated at the boundary against prompt injection; credentials remain in vaults/proxies outside sandbox payloads; secrets/PII are never logged.
- **Automation Ledger Safety (If Scheduled/Stateful)**: Static preferences are separated from mutable state bookmarks, and cursors advance **only after** verification and downstream delivery succeed.
- **Zero Debt Smuggling**: No unrequested `@ts-ignore`, `eslint-disable`, `# noqa`, commented-out code, or leftover `[DEBUG-*]` tags. Any deliberate shortcut carries `// shortcut: <limit> — upgrade when <trigger>`.
- **Domain Vocabulary**: Names match `docs/GLOSSARY.md` and repository conventions.

## Output Format for Reviewer
Return findings grouped strictly by severity:
- **BLOCKER** (`file:line`): Correctness bug, verifier weakening, broken contract, security/vault/injection flaw, or missing critical seam test. Must fix before merge.
- **WARNING** (`file:line`): Maintainability smell, shallow wrapper, or minor edge case. Fix if cheap; otherwise log.
- **VERIFICATION STAMP**: `verified_by: e2e | property | differential | unit | none` | `risk_tier: LOW | MEDIUM | HIGH`
- **VERDICT**: `APPROVE` (zero blockers) or `REQUEST_CHANGES` (list blockers).
