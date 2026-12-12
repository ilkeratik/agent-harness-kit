#!/usr/bin/env bash
# Antigravity PostToolUse hook: Observation masking / output-cap guard for run_command.
# When a shell command produces massive stdout (>220 lines or >16KB), spills the full
# output to artifactDirectoryPath/scratch/ (or TMPDIR) and replaces the tool result
# with a high-signal summary (head + error highlights + tail + file pointer).
set -euo pipefail

MAX_LINES="${MAX_TOOL_OUTPUT_LINES:-220}"
MAX_BYTES="${MAX_TOOL_OUTPUT_BYTES:-16384}"

payload="$(cat)"
tool_name="$(printf '%s' "$payload" | jq -r '.toolCall.name // ""' 2>/dev/null || true)"
if [ "$tool_name" != "run_command" ]; then
  printf '{}\n'
  exit 0
fi

raw_out="$(printf '%s' "$payload" | jq -r '
  (.toolResponse // .toolResult // .result // "")
  | if type == "object" then (.output // .stdout // tostring) else tostring end
' 2>/dev/null || true)"

if [ -z "$raw_out" ]; then
  printf '{}\n'
  exit 0
fi

byte_count="$(printf '%s' "$raw_out" | wc -c | tr -d ' ')"
line_count="$(printf '%s\n' "$raw_out" | wc -l | tr -d ' ')"

if [ "$byte_count" -le "$MAX_BYTES" ] && [ "$line_count" -le "$MAX_LINES" ]; then
  printf '{}\n'
  exit 0
fi

artifact_dir="$(printf '%s' "$payload" | jq -r '.artifactDirectoryPath // ""' 2>/dev/null || true)"
if [ -n "$artifact_dir" ]; then
  out_dir="$artifact_dir/scratch/tool-outputs"
else
  out_dir="${TMPDIR:-/tmp}/agent-harness-tool-outputs"
fi
mkdir -p "$out_dir"

ts="$(date +%Y%m%dT%H%M%S 2>/dev/null || echo "0")"
out_file="$out_dir/run_command_${ts}_$$.log"
printf '%s\n' "$raw_out" > "$out_file"

head_block="$(printf '%s\n' "$raw_out" | head -n 30)"
err_block="$(printf '%s\n' "$raw_out" | grep -nE 'ERROR|FAIL|FAILED|Exception|Traceback|panic:|AssertionError|fatal:|SyntaxError|TypeError' | head -n 35 || true)"
tail_block="$(printf '%s\n' "$raw_out" | tail -n 40)"

summary="[OUTPUT MASKED BY CONTEXT-BUDGET HOOK] run_command returned ${line_count} lines (${byte_count} bytes), exceeding budget (${MAX_LINES} lines / ${MAX_BYTES} bytes).
Full output saved to: ${out_file}
Inspect selectively with: rg -n <pattern> \"${out_file}\"  OR  python3 scripts/triage-logs.py \"${out_file}\"

--- HEAD (first 30 lines) ---
${head_block}"

if [ -n "$err_block" ]; then
  summary="${summary}

--- ERROR / FAILURE HIGHLIGHTS (up to 35 matches) ---
${err_block}"
fi

summary="${summary}

--- TAIL (last 40 lines) ---
${tail_block}"

jq -n --arg r "$summary" '{overwriteResult: $r}'
