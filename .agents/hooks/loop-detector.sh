#!/usr/bin/env bash
# Antigravity PostToolUse hook: doom-loop / edit-churn circuit breaker.
# Tracks per-file edit counts in artifactDirectoryPath/scratch/.hook_state.json
# and injects a 3-strike reconsideration notice when the same file is edited >= THRESHOLD times.
set -euo pipefail

THRESHOLD="${LOOP_EDIT_THRESHOLD:-5}"
payload="$(cat)"

conv_id="$(printf '%s' "$payload" | jq -r '.conversationId // "default"' 2>/dev/null || echo "default")"
artifact_dir="$(printf '%s' "$payload" | jq -r '.artifactDirectoryPath // ""' 2>/dev/null || true)"
target="$(printf '%s' "$payload" | jq -r '.toolCall.args.TargetFile // ""' 2>/dev/null || true)"

if [ -z "$target" ] || [ -z "$artifact_dir" ]; then
  printf '{}\n'
  exit 0
fi

state_dir="$artifact_dir/scratch"
mkdir -p "$state_dir"
state_file="$state_dir/.hook_state.json"
[ -f "$state_file" ] || printf '{}' > "$state_file"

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
