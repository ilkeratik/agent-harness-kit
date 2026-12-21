#!/usr/bin/env python3
"""Zero-dependency session transcript friction analyzer (Trace-to-Harness sensor).

Parses agent session transcripts (JSONL such as Antigravity transcript.jsonl or
generic tool-call logs) and emits a compact, secret-redacted friction report:
  1. Tool usage & error counts
  2. Edit-churn hotspot files (>= 3 edits)
  3. Repeated failing shell commands / error signatures
  4. Harness hook denials & circuit-breaker triggers
  5. Top context-flood tool outputs (by byte size)
  6. Concrete Harness Promotion Ladder suggestions (L1 Hook -> L2 Skill -> L3 Docs)

Usage:
  python3 scripts/triage-traces.py path/to/transcript.jsonl [--json]
"""
from __future__ import annotations

import argparse
import collections
import json
import pathlib
import re
import sys
from typing import Any

SECRET_PATTERNS = [
    re.compile(r"(Bearer\s+)[A-Za-z0-9._\-]{12,}", re.I),
    re.compile(r"\b(sk-[A-Za-z0-9]{16,}|gh[pousr]_[A-Za-z0-9]{20,}|AIza[0-9A-Za-z_\-]{20,})\b"),
    re.compile(r"((?:api[_-]?key|token|secret|password)\s*[=:]\s*['\"]?)([^\s'\",;]{8,})", re.I),
]

EDIT_TOOLS = {"write_to_file", "replace_file_content", "multi_replace_file_content", "edit_file", "Edit", "Write"}
READ_TOOLS = {"view_file", "read_file", "Read"}
SUBAGENT_TOOLS = {"invoke_subagent", "Task", "task"}
HOOK_SIGNALS = (
    "Blocked by ",
    "[HARNESS CIRCUIT BREAKER]",
    "[OUTPUT MASKED BY CONTEXT-BUDGET HOOK]",
    "Pre-completion gate failed:",
)


def redact(text: str) -> str:
    out = text
    out = SECRET_PATTERNS[0].sub(r"\1<REDACTED>", out)
    out = SECRET_PATTERNS[1].sub("<REDACTED>", out)
    out = SECRET_PATTERNS[2].sub(r"\1<REDACTED>", out)
    return out


def extract_events(obj: Any) -> list[dict[str, Any]]:
    """Normalize diverse JSONL transcript schemas into flat tool/result records."""
    events: list[dict[str, Any]] = []
    if not isinstance(obj, dict):
        return events

    # Pattern A: direct toolCall / tool_call record
    tc = obj.get("toolCall") or obj.get("tool_call")
    if isinstance(tc, dict):
        name = str(tc.get("name") or obj.get("tool") or "unknown")
        args = tc.get("args") or tc.get("arguments") or {}
        if isinstance(args, str):
            try:
                args = json.loads(args)
            except Exception:
                args = {"raw": args}
        resp = obj.get("toolResponse") or obj.get("toolResult") or obj.get("result") or obj.get("output") or ""
        err = obj.get("error") or ""
        events.append({"tool": name, "args": args if isinstance(args, dict) else {}, "result": resp, "error": err})
        return events

    # Pattern B: flat record with "tool" or "name"
    if "tool" in obj or ("type" in obj and "tool" in str(obj.get("type", "")).lower()):
        name = str(obj.get("tool") or obj.get("name") or "unknown")
        args = obj.get("args") or obj.get("input") or {}
        resp = obj.get("result") or obj.get("output") or obj.get("content") or ""
        err = obj.get("error") or ""
        events.append({"tool": name, "args": args if isinstance(args, dict) else {}, "result": resp, "error": err})
        return events

    # Pattern C: OpenAI / Anthropic message with tool_calls or content blocks
    for tc_item in obj.get("tool_calls", []) if isinstance(obj.get("tool_calls"), list) else []:
        if isinstance(tc_item, dict):
            fn = tc_item.get("function") if isinstance(tc_item.get("function"), dict) else tc_item
            name = str(fn.get("name") or "unknown")
            raw_args = fn.get("arguments") or fn.get("args") or {}
            if isinstance(raw_args, str):
                try:
                    raw_args = json.loads(raw_args)
                except Exception:
                    raw_args = {"raw": raw_args}
            events.append({"tool": name, "args": raw_args if isinstance(raw_args, dict) else {}, "result": "", "error": ""})

    content = obj.get("content")
    if isinstance(content, list):
        for block in content:
            if not isinstance(block, dict):
                continue
            btype = str(block.get("type", ""))
            if btype == "tool_use":
                events.append({
                    "tool": str(block.get("name") or "unknown"),
                    "args": block.get("input") if isinstance(block.get("input"), dict) else {},
                    "result": "",
                    "error": "",
                })
            elif btype == "tool_result":
                events.append({
                    "tool": str(block.get("name") or "tool_result"),
                    "args": {},
                    "result": block.get("content") or "",
                    "error": "tool_result_error" if block.get("is_error") else "",
                })

    return events


def stringify_result(val: Any) -> str:
    if isinstance(val, str):
        return val
    if val is None:
        return ""
    try:
        return json.dumps(val, ensure_ascii=False)
    except Exception:
        return str(val)


def analyze_paths(paths: list[pathlib.Path]) -> dict[str, Any]:
    total_records = 0
    tool_counts: collections.Counter[str] = collections.Counter()
    tool_errors: collections.Counter[str] = collections.Counter()
    file_edits: collections.Counter[str] = collections.Counter()
    failed_cmds: collections.Counter[str] = collections.Counter()
    hook_hits: collections.Counter[str] = collections.Counter()
    redundant_reads: collections.Counter[str] = collections.Counter()
    heaviest_outputs: list[tuple[int, str, str]] = []
    subagent_spawns = 0
    last_read_sig = ""

    for path in paths:
        last_read_sig = ""
        lines = sys.stdin.read().splitlines() if str(path) == "-" else path.read_text(encoding="utf-8", errors="replace").splitlines()
        for line in lines:
            line = line.strip()
            if not line:
                continue
            try:
                obj = json.loads(line)
            except json.JSONDecodeError:
                continue
            total_records += 1

            for ev in extract_events(obj):
                tool = ev["tool"]
                args = ev["args"]
                res_str = stringify_result(ev["result"])
                err_str = stringify_result(ev["error"])
                combined = f"{res_str}\n{err_str}"
                tool_counts[tool] += 1

                # Track edit churn & Unhobbling anti-patterns (redundant re-read rituals & subagent over-delegation)
                if tool in EDIT_TOOLS:
                    target = str(args.get("TargetFile") or args.get("AbsolutePath") or args.get("path") or args.get("file_path") or "")
                    if target:
                        file_edits[target] += 1
                    last_read_sig = ""
                elif tool in READ_TOOLS:
                    rpath = str(args.get("AbsolutePath") or args.get("Path") or args.get("file_path") or args.get("path") or "")
                    sline = str(args.get("StartLine") or args.get("offset") or "")
                    eline = str(args.get("EndLine") or args.get("limit") or "")
                    sig = f"{rpath}:{sline}-{eline}"
                    if rpath and sig == last_read_sig:
                        redundant_reads[sig] += 1
                    last_read_sig = sig
                elif tool in SUBAGENT_TOOLS:
                    subagent_spawns += 1
                    last_read_sig = ""
                else:
                    last_read_sig = ""

                # Track failures
                is_err = bool(err_str) or bool(re.search(r"exited with code [1-9][0-9]*|\"decision\"\s*:\s*\"deny\"|Traceback|AssertionError|\bFAILED\b", combined))
                if is_err:
                    tool_errors[tool] += 1
                    if tool == "run_command":
                        cmd = re.sub(r"\s+", " ", str(args.get("CommandLine") or args.get("command") or "")).strip()[:120]
                        if cmd:
                            failed_cmds[redact(cmd)] += 1

                # Track harness hook signals
                for sig in HOOK_SIGNALS:
                    if sig in combined:
                        hook_hits[sig] += 1

                # Track heaviest outputs (context-flood candidates)
                size_bytes = len(res_str.encode("utf-8", errors="replace"))
                if size_bytes >= 2048:
                    label = str(args.get("CommandLine") or args.get("AbsolutePath") or args.get("TargetFile") or tool)[:80]
                    heaviest_outputs.append((size_bytes, tool, redact(label)))

    heaviest_outputs.sort(key=lambda x: -x[0])
    churn_files = [(f, c) for f, c in file_edits.most_common(10) if c >= 3]
    repeated_failed_cmds = [(cmd, c) for cmd, c in failed_cmds.most_common(10) if c >= 2]

    recommendations: list[str] = []
    if churn_files:
        recommendations.append("L1/L2 [Edit Churn]: Files edited >=3 times indicate missing spec clarity or failing local repro. Add a targeted RED test or tighten PLAN.md seam contract.")
    if repeated_failed_cmds:
        recommendations.append("L1 [Repeated Command Failures]: Promote recurring build/lint/test prerequisites into scripts/verify-floor.sh or AGENTS.md Validation Menu.")
    if heaviest_outputs and heaviest_outputs[0][0] >= 16384:
        recommendations.append("L1 [Context Flood]: Tool output exceeded 16KB. Ensure output-cap-mask.sh is active and use scripts/triage-logs.py or rg/jq filters.")
    if hook_hits:
        recommendations.append("L2/L3 [Hook Friction]: Inspect recurring hook denials—either the guardrail caught real drift (keep) or rules/skills need clearer remediation examples.")
    if redundant_reads:
        recommendations.append("Unhobbling [Redundant Read/Lookup Ritual]: Back-to-back identical file reads detected (+23% token waste). Strip 'double-check your lookup' prompt crutches.")
    total_edits = sum(file_edits.values())
    if subagent_spawns >= 2 and total_edits <= 1:
        recommendations.append("Unhobbling [Subagent Over-Delegation]: Spawned >=2 subagents on a <=1-edit session (+55% token overhead). Handle T0/T1 lookups directly in the main agent.")
    if not recommendations:
        recommendations.append("Clean session: no major edit churn, repeated command failures, unhobbling rituals, or context floods detected.")

    return {
        "total_records": total_records,
        "tool_counts": dict(tool_counts.most_common(15)),
        "tool_errors": dict(tool_errors.most_common(15)),
        "edit_churn_files": churn_files,
        "repeated_failed_commands": repeated_failed_cmds,
        "redundant_reads": redundant_reads.most_common(5),
        "subagent_spawns": subagent_spawns,
        "hook_signals": dict(hook_hits.most_common(10)),
        "heaviest_outputs": [{"bytes": b, "tool": t, "target": lbl} for b, t, lbl in heaviest_outputs[:5]],
        "recommendations": recommendations,
    }


def format_markdown(report: dict[str, Any]) -> str:
    lines = [
        "# Session Trace Friction Report",
        f"- **Records scanned**: {report['total_records']}",
        f"- **Tool calls**: {', '.join(f'{k}={v}' for k, v in report['tool_counts'].items()) or 'none'}",
        f"- **Tool errors**: {', '.join(f'{k}={v}' for k, v in report['tool_errors'].items()) or 'none'}",
    ]
    if report["edit_churn_files"]:
        lines.append("\n## Edit-Churn Hotspots (>=3 edits)")
        for path, cnt in report["edit_churn_files"]:
            lines.append(f"- `{path}`: {cnt} edits")
    if report["repeated_failed_commands"]:
        lines.append("\n## Repeated Failing Commands (>=2 failures)")
        for cmd, cnt in report["repeated_failed_commands"]:
            lines.append(f"- `{cmd}`: {cnt} failures")
    if report.get("redundant_reads"):
        lines.append("\n## Redundant Read/Lookup Rituals (Unhobbling Audit)")
        for sig, cnt in report["redundant_reads"]:
            lines.append(f"- `{sig}`: {cnt} redundant back-to-back read(s)")
    if report["hook_signals"]:
        lines.append("\n## Harness Hook Signals")
        for sig, cnt in report["hook_signals"].items():
            lines.append(f"- `{sig}`: {cnt}x")
    if report["heaviest_outputs"]:
        lines.append("\n## Heaviest Tool Outputs (Context-Flood Candidates)")
        for item in report["heaviest_outputs"]:
            lines.append(f"- `{item['tool']}` ({item['bytes']} bytes): `{item['target']}`")
    lines.append("\n## Harness Promotion Suggestions")
    for rec in report["recommendations"]:
        lines.append(f"- {rec}")
    return "\n".join(lines) + "\n"


def main() -> None:
    parser = argparse.ArgumentParser(description="Deterministic friction analyzer for agent session JSONL transcripts.")
    parser.add_argument("inputs", nargs="+", help="Transcript .jsonl file(s) or '-' for stdin")
    parser.add_argument("--json", action="store_true", dest="as_json", help="Emit JSON instead of Markdown")
    args = parser.parse_args()

    paths = [pathlib.Path(p) for p in args.inputs]
    for p in paths:
        if str(p) != "-" and not p.is_file():
            print(f"Error: transcript file not found: {p}", file=sys.stderr)
            sys.exit(1)

    report = analyze_paths(paths)
    if args.as_json:
        print(json.dumps(report, indent=2))
    else:
        print(format_markdown(report), end="")


if __name__ == "__main__":
    main()
