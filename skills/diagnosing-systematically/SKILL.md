---
name: diagnosing-systematically
description: Use on any bug, test failure, crash, performance regression, or unfamiliar binary/system investigation before proposing fixes. Enforces a RED repro gate, observed/inferred evidence ledger, fail-loud source checks, single-variable testing, and a 3-strike architecture stop.
---
# Diagnosing Systematically

Guess-and-check thrashing is the slowest way to fix a hard bug. Lock a tight feedback oracle first; once a deterministic `RED` command exists, root-cause isolation becomes mechanical.

## When to Use vs. Skip
- **Use when**: Something is broken, flaky, silently degraded, slow, or opaque (test failure, crash, prod regression, background automation gap, legacy/reverse-engineering investigation).
- **When NOT to use**: Building greenfield features on passing baselines (`implementing-with-tdd`).

## Hard-Gated 5-Phase Loop
```markdown
Diagnosis Gates:
- [ ] Gate 1: RED Oracle & Scope Freeze (one named command reproduces the exact failure)
- [ ] Gate 2: Minimize & Evidence Ledger (OBSERVED / INFERRED / UNKNOWN + fail-loud source check)
- [ ] Gate 3: Ranked Hypotheses & Tagged Probes (3 falsifiable predictions; [DEBUG-xxxx]; 1 variable/run)
- [ ] Gate 4: Root-Cause Fix & Seam Regression Test (fix producer, not symptom; 3-strike stop)
- [ ] Gate 5: Sanitize, Verify & Learn (zero [DEBUG-] tags; verify-floor.sh; stage Gotcha if reusable)
```

### Gate 1: RED Oracle & Scope Freeze (No Theory Before Red)
1. **Bounded Triage**: Check stack trace, `git diff`, and history (`git log -S "<sym>" -n 5`, `git log -L :<fn>:<file> -n 3`). Slice logs `>500` lines with `python3 scripts/triage-logs.py <log>` or bounded `rg -n -C 3`—never `cat` whole logs/bundles. If `kgflow` is active, call `kg_context(symptom)` + `kg_query(failing_symbol, mode="impact")`.
2. Run **one named command** (test, CLI repro, or bounded fault/load chaos probe for race/timeout bugs) that deterministically reproduces `RED` on *this exact failure*. State exact environment blockers if un-reproducible.
3. **Scope Freeze**: Lock edits strictly to files causally connected to this bug (use `.agents/.freeze` if surgical).

### Gate 2: Minimize, Offload & Trace to Producer
- **Offload Broad Sweeps (`>5` files / binaries)**: Delegate to `context-investigator` ([references/context-log-and-reverse-engineering.md](references/context-log-and-reverse-engineering.md)) writing `scratch/dossier.md` and returning compact `[OBSERVED]` facts + `unenforced assumptions`.
- **Fail-Loud Audit**: Check whether upstream sources/jobs failed silently (swallowed exceptions, fixed time-window gaps, premature bookmark commits) rather than assuming input completeness.
- Maintain an Evidence Ledger ([references/evidence-ledger.md](references/evidence-ledger.md)) separating `[OBSERVED <file:line | addr>]`, `[DERIVED]`, `[INFERRED]`, and `[UNKNOWN — searched <scope>]`.

### Gate 3 & 4: Single-Variable Probes, Root-Cause Fix & 3-Strike Stop
- Rank 3–5 hypotheses with falsifiable predictions; tag temporary probes `[DEBUG-a4f2]`; redact secrets as `<REDACTED>`. Test **one variable per run** and revert falsified probes immediately.
- **3-Strike Architecture Stop**: If **3 fix attempts fail** (or spawn whack-a-mole regressions), **STOP CODING** and escalate the 3 falsified hypotheses + structural options to the user.
- Write a regression test at the public seam (`RED`), fix the root producer (`GREEN`), and harden trust boundaries so future failures fail loudly.

### Gate 5: Sanitize, Ground & Capture Gotchas
- Run `rg "\[DEBUG-"` and `bash scripts/verify-floor.sh` (plus `kg_ingest` + `kg_verify` if `kgflow` is active).
- If the bug exposed a non-obvious repo footgun, stage an evidence-backed lesson (`kg_learn(action="record" -> "propose")` or `.agents/lessons.md`).

## Gotchas
- **Symptom guards at the crash site**: Adding `if (!x) return` masks silent data corruption upstream—always trace backward to where bad state entered.
