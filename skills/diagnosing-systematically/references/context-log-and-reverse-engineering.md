# Smart Context Hygiene, Log/Issue Search & Reverse Engineering

Distilled from `morluto/rea` (`rea-analysis-optimization`, `reverse-engineer-anything`), Trail of Bits (`audit-context-building`, `regression-hunt`, `dwarf-expert`), and 2026 ContextBench / CLM research.

## 1. The 4-Step Context Funnel (Never Dump Whole Files or Logs)
Push filtering and projection to deterministic CLI tools *before* tokens enter the LLM context:
1. **Locate (`O(1)` tokens)**:
   - Code symbols / callers: `rg -n --max-count 30 "<symbol>" src/` (or `kg_query(mode="symbol")` / `kg_context` when `kgflow` is active).
   - File map: `rg --files` or `find . -maxdepth 3 -not -path '*/.*'`.
2. **Slice (`<= 120–200` lines)**:
   - Read **only** the target function/window (`view_file` with `StartLine`..`EndLine`, or `sed -n '120,210p' file`).
   - JSON / JSONL / HAR: project keys first (`jq -c '{ts,level,msg,err}' file.jsonl | tail -n 80`)—never read raw payloads.
3. **Triage Massive Logs (`>500` lines)**:
   - Run `python3 scripts/triage-logs.py <logfile_or_stdin>` (or `rg -n -C 3 "FATAL|ERROR|Exception|panic" app.log | tail -n 120`) to get deduplicated signature counts + first/latest crash windows with secrets redacted.
   - Always bound live log commands: `docker compose logs --tail 150 <svc>`, `kubectl logs --tail=150 <pod>`, `journalctl -n 150`.
4. **Subagent Dossier Offloading (Trail of Bits Pattern)**:
   - When an investigation spans `>5` files, massive logs, or unfamiliar subsystems, dispatch a **read-only subagent** (`research` / `@explore`) to write structured per-module notes to disk (`scratch/dossier.md`) and return **only** a 20-line index + `unenforced assumptions` + `open questions` to your main context.

## 2. Smart Issue, Commit & Regression Archaeology
Before inventing theories on an unfamiliar bug, run targeted 10-second history checks:
- **Exact line / function evolution**: `git log -L :<funcName>:<path/to/file> -n 3`
- **Pickaxe (when was symbol/string added or changed?)**: `git log -S "<identifier_or_error_code>" --oneline -n 10`
- **Bisect deterministic regressions**: `git bisect start HEAD <good_sha> && git bisect run <red_oracle_cmd>`
- **Prior Issues / PRs (when `gh` is connected)**: `gh issue list --state all --search "<error_signature>" --limit 10` and `gh pr list --state merged --search "<file_or_symbol>" --limit 5`

## 3. Reverse Engineering & Opaque / Binary System Playbook (`REA` + Trail of Bits)
When source code is missing, minified, bundled (Electron `app.asar`, Webpack/Vite, APK, WASM), or compiled (ELF/PE/Mach-O):
1. **Pass-1 Surface Triage (32 KB Budget — Never Decompile Everything)**:
   - Identify artifact & mitigations first: `file <bin>`, `checksec` / `readelf -h -d <bin>` / `otool -hv -L <bin>`, `nm -D` / `objdump -T` (imports/exports), `strings -n 6 <bin> | rg -i "<keyword>|http|err|key" | head -n 80`.
   - For JS/Electron bundles: inspect `package.json` entrypoints or ASAR header/file list first; extract and pretty-print **only** the specific chunk containing the target symbol/route.
2. **Demand-Driven Static Decompilation (Target Function Only)**:
   - If `rea` / `GhidraMCP` / `radare2-mcp` is connected: start at `detail: "summary"`, follow xrefs (`axto` / callers) from the anchor string/import/export, and decompile **one function at a time** along the causal path.
   - CLI fallback without MCP: `r2 -q -c 'aaa; afl~<filter>; s <sym_or_addr>; pdf' <bin>` or `objdump -d --disassemble=<sym> <bin>` (never `objdump -d <whole_binary>`).
3. **Pair Static Claims with a Runtime Oracle**:
   - Decompiler pseudocode is an *approximation* (`[INFERRED]`), not ground truth. Confirm register/arg/wire values dynamically at boundaries (`strace -f -e trace=network,file -s 128`, `ltrace`, `gdb -batch -ex "b <sym>" -ex "run" -ex "bt"`, or `mitmproxy`/`tshark` field filters) and record `[OBSERVED <addr | syscall>]` in the Evidence Ledger.
4. **Assumption Tracking**:
   - Explicitly flag invariants the binary/callee assumes without checking as `assumption: nothing found`—these are the primary root causes of crashes and vulnerabilities.
