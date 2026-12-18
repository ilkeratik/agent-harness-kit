#!/usr/bin/env bash
# Antigravity PostToolUse hook: doom-loop / edit-churn & failing-command circuit breaker.
# Tracks per-file edit counts and consecutive failing run_command signatures in
# artifactDirectoryPath/scratch/.hook_state.json and injects a 3-strike notice.
set -euo pipefail

THRESHOLD="${LOOP_EDIT_THRESHOLD:-5}"
CMD_THRESHOLD="${LOOP_CMD_THRESHOLD:-3}"
payload="$(cat)"

conv_id="$(printf '%s' "$payload" | jq -r '.conversationId // "default"' 2>/dev/null || echo "default")"
artifact_dir="$(printf '%s' "$payload" | jq -r '.artifactDirectoryPath // ""' 2>/dev/null || true)"
tool_name="$(printf '%s' "$payload" | jq -r '.toolCall.name // ""' 2>/dev/null || true)"

if [ -z "$artifact_dir" ]; then
  printf '{}\n'
  exit 0
fi

state_dir="$artifact_dir/scratch"
mkdir -p "$state_dir"
state_file="$state_dir/.hook_state.json"
[ -f "$state_file" ] || printf '{}' > "$state_file"

# Case 1: Repeated failing shell command circuit breaker
if [ "$tool_name" = "run_command" ]; then
  cmd_line="$(printf '%s' "$payload" | jq -r '.toolCall.args.CommandLine // ""' 2>/dev/null || true)"
  if [ -z "$cmd_line" ]; then
    printf '{}\n'
    exit 0
  fi

  exit_code="$(printf '%s' "$payload" | jq -r '(.toolResponse.exitCode // .toolResult.exitCode // "") | tostring' 2>/dev/null || true)"
  raw_out="$(printf '%s' "$payload" | jq -r '
    (.toolResponse // .toolResult // .result // "")
    | if type == "object" then (.output // .stdout // tostring) else tostring end
  ' 2>/dev/null || true)"

  failed=0
  if [ -n "$exit_code" ] && [ "$exit_code" != "0" ]; then
    failed=1
  elif printf '%s' "$raw_out" | grep -Eq 'exited with code [1-9][0-9]*'; then
    failed=1
  fi

  norm_cmd="$(printf '%s' "$cmd_line" | tr -s '[:space:]' ' ' | cut -c1-160)"
  key="${conv_id}::cmd::${norm_cmd}"

  if [ "$failed" -eq 0 ]; then
    tmp="$(mktemp)"
    jq --arg k "$key" 'del(.[$k])' "$state_file" > "$tmp" && mv "$tmp" "$state_file"
    printf '{}\n'
    exit 0
  fi

  count="$(jq -r --arg k "$key" '(.[$k] // 0) + 1' "$state_file" 2>/dev/null || echo 1)"
  tmp="$(mktemp)"
  jq --arg k "$key" --argjson c "$count" '.[$k] = $c' "$state_file" > "$tmp" && mv "$tmp" "$state_file"

  if [ "$count" -ge "$CMD_THRESHOLD" ] && [ $((count % CMD_THRESHOLD)) -eq 0 ]; then
    notice="[HARNESS CIRCUIT BREAKER] Command '${norm_cmd}' has failed ${count} consecutive times in this session. Pause and apply the 3-Strike Architecture Stop: stop re-running the same failing command, re-examine root cause via diagnosing-systematically, record dead ends, or escalate."
    if [ -n "$raw_out" ]; then
      # Guard against racing with output-cap-mask.sh: never re-dump unbounded stdout into context
      out_bytes="$(printf '%s' "$raw_out" | wc -c | tr -d ' ')"
      out_lines="$(printf '%s\n' "$raw_out" | wc -l | tr -d ' ')"
      if [ "$out_bytes" -gt "${MAX_TOOL_OUTPUT_BYTES:-16384}" ] || [ "$out_lines" -gt "${MAX_TOOL_OUTPUT_LINES:-220}" ]; then
        bounded_out="$(printf '%s\n' "$raw_out" | head -n 20)
... [TRUNCATED ${out_lines} lines / ${out_bytes} bytes by loop-detector] ...
$(printf '%s\n' "$raw_out" | tail -n 30)"
      else
        bounded_out="$raw_out"
      fi
      msg="${bounded_out}

${notice}"
    else
      msg="$notice"
    fi
    jq -n --arg r "$msg" '{overwriteResult: $r}'
    exit 0
  fi

  printf '{}\n'
  exit 0
fi

# Case 2: Per-file edit churn circuit breaker
target="$(printf '%s' "$payload" | jq -r '.toolCall.args.TargetFile // ""' 2>/dev/null || true)"
if [ -z "$target" ]; then
  printf '{}\n'
  exit 0
fi

key="${conv_id}::${target}"
count="$(jq -r --arg k "$key" '(.[$k] // 0) + 1' "$state_file" 2>/dev/null || echo 1)"
tmp="$(mktemp)"
jq --arg k "$key" --argjson c "$count" '.[$k] = $c' "$state_file" > "$tmp" && mv "$tmp" "$state_file"

if [ "$count" -ge "$THRESHOLD" ] && [ $((count % THRESHOLD)) -eq 0 ]; then
  msg="Edit applied to '${target}'. [HARNESS CIRCUIT BREAKER] You have edited '${target}' ${count} times in this session. Pause and apply the 3-Strike Architecture Stop: re-read the error/spec from first principles, record dead ends in PLAN.md / evidence-ledger, and reconsider the root cause or escalate before editing again."
  jq -n --arg r "$msg" '{overwriteResult: $r}'
  exit 0
fi

printf '{}\n'
