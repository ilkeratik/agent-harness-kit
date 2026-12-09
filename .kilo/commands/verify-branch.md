---
description: Run two-axis verification (computational floor + fresh-context @adversarial-reviewer + runtime legibility) before finishing a branch or PR
agent: code
variant: high
---
Verify the current working tree or branch before completion by loading and following the `verifying-and-reviewing` skill:

1. Run `bash scripts/verify-floor.sh` (if present) plus the repository's typecheck, lint, and affected test suites.
2. Invoke `@adversarial-reviewer` in an isolated subagent context with ONLY the user's specification / `PLAN.md` acceptance criteria, `git diff`, and Gate 1 test output.
3. Fix any `BLOCKER` findings (capped at 2–3 bounded rounds) and re-run Gate 1 after the final edit.
4. Perform the lowest-cost runtime/UI legibility check applicable, update `PLAN.md`, and report verified evidence.
