---
name: diagnosing-systematically
description: Use on any bug, test failure, crash, performance regression, or unfamiliar binary/system investigation before proposing fixes. Enforces a RED repro gate, observed/inferred evidence ledger, single-variable testing, and a 3-strike architecture stop.
---
# Diagnosing Systematically

Guess-and-check thrashing is the slowest way to fix a hard bug. Lock a tight feedback oracle first; once a deterministic `RED` command exists, bisection and root-cause isolation become mechanical.

## When to Use vs. Skip
- **Use when**: Something is broken, flaky, slow, or opaque (test failure, runtime crash, prod regression, multi-service mismatch, legacy/reverse-engineering investigation).
- **When NOT to use**: Building greenfield features with passing baselines (`implementing-with-tdd`).

## Hard-Gated 5-Phase Loop
Phases are **gates**, not suggestions. Do not enter Phase `N+1` until Phase `N`'s exit criterion holds.
```markdown
Diagnosis Gates:
- [ ] Gate 1: RED Oracle & Scope Freeze (one named command reproduces the exact reported failure)
- [ ] Gate 2: Minimize & Evidence Ledger (trace data flow; separate OBSERVED / INFERRED / UNKNOWN + kgflow refs)
- [ ] Gate 3: Ranked Hypotheses & Tagged Instrumentation (3 falsifiable predictions; [DEBUG-xxxx] logs)
- [ ] Gate 4: Root-Cause Fix & Defense-in-Depth Test (1 minimal change; red→green regression test)
- [ ] Gate 5: Sanitize, Verify & Learn (zero [DEBUG-] tags; kg_ingest + kg_verify; stage lesson if reusable)
```

### Gate 1: RED Oracle & Scope Freeze (Iron Law: No Theory Before Red)
1. **Bounded Triage (Never Dump Huge Logs/Files)**: Read the stack trace, `git diff`, and targeted history (`git log -S "<sym>" -n 5`, `git log -L :<fn>:<file> -n 3`, or `gh issue list --search "<err>" --limit 10`). For logs `>500` lines, slice with `python3 scripts/triage-logs.py <log>` or `rg -n -C 3 "ERROR|Exception|panic"`—never `cat` whole logs/bundles.
   - **If `kgflow` MCP is connected**: call `kg_context(symptom)` and `kg_impact(failing_symbol)` in one token-budgeted call.
2. Build and run **one named command** (test, script, `curl`, or CLI/binary repro) that exits/outputs `RED` on *this exact bug*.
   - **Gate Block**: Do not offer root-cause theories or edit production logic before showing the `RED` command and output. If an environment constraint prevents reproduction, state the exact blocker and ask the user.
3. **Scope Freeze**: Lock edits strictly to files causally connected to this bug—zero drive-by cleanups.

### Gate 2: Minimize, Offload & Trace (Source or Binary/RE)
- **Context Offloading**: If tracing crosses `>5` files, massive logs, or opaque/binary targets, read [references/context-log-and-reverse-engineering.md](references/context-log-and-reverse-engineering.md) and delegate broad sweeps to a read-only subagent that writes `scratch/dossier.md` and returns only compact citations + `unenforced assumptions`.
- **Reverse Engineering (Binaries / Minified Bundles / Protocols)**: Triage surface first (`file`/`readelf`/`strings` + `rg`); disassemble/decompile **one target function at a time** via xrefs (`rea` / Ghidra / `r2` / `objdump --disassemble=<sym>`), and verify static pseudocode (`[INFERRED]`) against a runtime trace (`strace`/`gdb`/wire capture → `[OBSERVED]`).
- Shrink reproduction input to minimal form; trace bad values backward across boundaries to their **producer/origin** (never slap a symptom check at the crash site).
- Maintain an Evidence Ledger ([references/evidence-ledger.md](references/evidence-ledger.md)) separating `[OBSERVED <file:line | addr>]`, `[DERIVED]`, `[INFERRED]`, and `[UNKNOWN — searched <scope>]` (plus `[ref: <node_id>]` when `kgflow` is active).

### Gate 3: Ranked Hypotheses & Clean Instrumentation
- Write 3–5 concise, ranked hypotheses, each with a **falsifiable prediction** ("If H1 is true, logging X at `file:line` will show Y").
- Tag every temporary diagnostic log with a unique token (e.g., `[DEBUG-a4f2]`).
- **Secret Redaction**: Redact tokens, keys, cookies, and PII as `<REDACTED>` before quoting any log, HAR, or dump.
- Test **one variable at a time**. Revert failed probes immediately—never stack patches on top of failed patches.

### Gate 4: Root-Cause Fix, Regression Seam & 3-Strike Stop
- **3-Strike Architecture Stop**: If **3 fix attempts fail** (or each fix spawns a new symptom elsewhere), **STOP CODING**. The architecture or mental model is wrong. Present the 3 falsified hypotheses and discuss structural options with the user before Fix #4.
- Write the regression test at the real call-site seam (`RED`), apply the single root-cause fix (`GREEN`), and add defense-in-depth validation at trust boundaries where bad data entered. *(If no clean test seam exists without mocking away reality, report the missing seam explicitly rather than writing a tautological mock test.)*

### Gate 5: Cleanup, Grounding Proof & Gated Learning
- Run `rg "\\[DEBUG-" ` and `bash scripts/verify-floor.sh` (if present) to confirm zero leftover instrumentation.
- **If `kgflow` MCP is connected**:
  1. Run `kg_ingest(paths=[...changed files])` and `kg_verify(final_summary)` (also checks zero `[DEBUG-*]` tags in code blocks and validates `[OBSERVED]` spans).
  2. If the root cause exposed a non-obvious project invariant or trap, call `kg_record_lesson(task_summary, insight, evidence_refs=[...], anti_pattern=...)` → `kg_propose_boost(lesson_id)` so the user can review and promote it into a skill with `kgflow boost apply`.
- Re-run the original Gate 1 oracle + neighboring test suite; state which hypothesis won.

## Anti-Rationalization Guards
| Excuse / Trap | Reality & Required Action |
| :--- | :--- |
| "I see the obvious bug in the code, skip the repro" | Symptom fixes leave the real path broken. Run a `RED` command first—takes 30 seconds for simple bugs. |
| "Let me try changing A and B together to save a run" | Bundled edits destroy causality when it fails or half-works. One variable per run. |
| "Attempt 3 almost worked, just one more tweak" | 3 failed fixes = wrong model/architecture. Hard stop and escalate. |