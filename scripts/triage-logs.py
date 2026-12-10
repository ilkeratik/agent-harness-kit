#!/usr/bin/env python3
"""Smart Log, JSONL, and Stack-Trace Triage Helper (0-dependency context saver).

Summarizes massive log files, JSONL agent/app traces, or piped command output into
a compact, token-budgeted digest (~40-80 lines) with automatic secret redaction:
- Total line/byte count & first/last timestamps
- Top deduplicated ERROR/WARN/FATAL/Exception/panic signatures with exact line numbers
- First & most recent failure context windows (+/- 3 lines)

Usage:
  python3 scripts/triage-logs.py /path/to/huge.log [--max-context 25] [--pattern "ERROR|Exception"]
  docker compose logs --tail 2000 api | python3 scripts/triage-logs.py -
"""
from __future__ import annotations

import argparse
import collections
import json
import re
import sys

ERROR_RE = re.compile(
    r"\b(FATAL|CRITICAL|ERROR|ERR|EXCEPTION|TRACEBACK|PANIC|SEGFAULT|SIGSEGV|FAIL(?:ED)?)\b",
    re.I,
)
SECRET_RE = re.compile(
    r"(?i)(bearer\s+[A-Za-z0-9._\-]+|gh[pousr]_[A-Za-z0-9]{20,}|sk-[A-Za-z0-9\-_]{20,}|"
    r"(?:api[_-]?key|token|secret|password|authorization)\s*[:=]\s*['\"]?[A-Za-z0-9._\-/+=]{12,}['\"]?)"
)
TS_RE = re.compile(r"\d{4}-\d{2}-\d{2}[T ]\d{2}:\d{2}:\d{2}(?:\.\d+)?(?:Z|[+-]\d{2}:?\d{2})?")
NORM_NUM_RE = re.compile(r"\b(?:0x[0-9a-fA-F]+|\d{2,}|[0-9a-f]{8}-[0-9a-f-]{27})\b")


def redact(line: str) -> str:
    line = SECRET_RE.sub("<REDACTED>", line.rstrip("\r\n"))
    return line[:280] + (" ...[truncated]" if len(line) > 280 else "")


def format_jsonl_if_needed(raw: str) -> str:
    stripped = raw.strip()
    if not (stripped.startswith("{") and stripped.endswith("}")):
        return raw
    try:
        obj = json.loads(stripped)
    except json.JSONDecodeError:
        return raw
    if not isinstance(obj, dict):
        return raw
    parts = []
    for key in ("timestamp", "ts", "time", "level", "severity", "logger", "service", "event", "msg", "message", "error", "err", "stack"):
        if key in obj and obj[key] not in (None, ""):
            val = obj[key]
            parts.append(f"{key}={val if isinstance(val, str) else json.dumps(val)}")
    return " ".join(parts) if parts else raw


def normalize_signature(line: str) -> str:
    cleaned = TS_RE.sub("<TS>", line)
    cleaned = NORM_NUM_RE.sub("<N>", cleaned)
    return cleaned[:160]


def main() -> None:
    ap = argparse.ArgumentParser(description="Token-budgeted smart log & JSONL triage")
    ap.add_argument("source", help="Log/JSONL file path or '-' for stdin")
    ap.add_argument("--pattern", default="", help="Custom regex to match instead of default ERROR/Exception/panic")
    ap.add_argument("--top", type=int, default=8, help="Max deduplicated error signatures to show")
    ap.add_argument("--context", type=int, default=2, help="Surrounding lines around first & latest hit")
    args = ap.parse_args()

    matcher = re.compile(args.pattern, re.I) if args.pattern else ERROR_RE
    stream = sys.stdin if args.source == "-" else open(args.source, "r", encoding="utf-8", errors="replace")

    total_lines = 0
    total_bytes = 0
    first_ts: str | None = None
    last_ts: str | None = None

    sig_counts: collections.Counter[str] = collections.Counter()
    sig_first_line: dict[str, tuple[int, str]] = {}
    ring: collections.deque[tuple[int, str]] = collections.deque(maxlen=max(args.context, 1) + 1)

    first_window: list[tuple[int, str]] = []
    first_remaining = 0
    latest_hit_center: list[tuple[int, str]] = []
    latest_remaining = 0
    latest_window: list[tuple[int, str]] = []
    total_hits = 0

    with stream:
        for idx, raw_line in enumerate(stream, 1):
            total_lines = idx
            total_bytes += len(raw_line)
            formatted = redact(format_jsonl_if_needed(raw_line))

            ts_m = TS_RE.search(formatted)
            if ts_m:
                if first_ts is None:
                    first_ts = ts_m.group(0)
                last_ts = ts_m.group(0)

            if first_remaining > 0:
                first_window.append((idx, formatted))
                first_remaining -= 1
            if latest_remaining > 0:
                latest_window.append((idx, formatted))
                latest_remaining -= 1

            if matcher.search(formatted):
                total_hits += 1
                sig = normalize_signature(formatted)
                sig_counts[sig] += 1
                if sig not in sig_first_line:
                    sig_first_line[sig] = (idx, formatted)
                if not first_window:
                    first_window = list(ring) + [(idx, formatted)]
                    first_remaining = args.context
                latest_hit_center = list(ring) + [(idx, formatted)]
                latest_window = list(latest_hit_center)
                latest_remaining = args.context

            ring.append((idx, formatted))

    print(f"=== LOG TRIAGE SUMMARY ({args.source}) ===")
    print(f"Lines: {total_lines} | Bytes: {total_bytes} | Matched error lines: {total_hits}")
    if first_ts or last_ts:
        print(f"Time span: {first_ts or '?'} -> {last_ts or '?'}")

    if not total_hits:
        print("\nNo lines matched error filter. Last 10 lines:")
        for lno, txt in list(ring)[-10:]:
            print(f"  L{lno}: {txt}")
        return

    print(f"\n--- Top {min(args.top, len(sig_counts))} Deduplicated Signatures ---")
    for sig, count in sig_counts.most_common(args.top):
        lno, sample = sig_first_line[sig]
        print(f"  [{count}x] (first @ L{lno}) {sample}")

    print("\n--- First Hit Window ---")
    for lno, txt in first_window:
        print(f"  L{lno}: {txt}")

    if latest_window and latest_window[0][0] != first_window[0][0]:
        print("\n--- Latest Hit Window ---")
        for lno, txt in latest_window:
            print(f"  L{lno}: {txt}")


if __name__ == "__main__":
    main()
