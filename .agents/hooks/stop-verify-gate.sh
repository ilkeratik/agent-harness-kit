#!/usr/bin/env bash
# Antigravity Stop hook: Pre-Completion Verification Gate (sensor-gated Ralph loop).
# Runs on normal turn completion (NO_TOOL_CALL) when continuationActive is false.
# Blocks premature completion if dirty code has [DEBUG-*] tags or scripts/verify-floor.sh fails.
set -euo pipefail

payload="$(cat)"
reason="$(printf '%s' "$payload" | jq -r '.terminationReason // ""' 2>/dev/null || true)"
cont="$(printf '%s' "$payload" | jq -r '.continuationActive // false' 2>/dev/null || echo "false")"
cwd="$(printf '%s' "$payload" | jq -r '.cwd // ""' 2>/dev/null || true)"

# Only gate normal completions, and never loop infinitely if already continuing.
if [ "$reason" != "NO_TOOL_CALL" ] || [ "$cont" = "true" ] || [ -z "$cwd" ] || [ ! -d "$cwd" ]; then
  printf '{"decision":"allow"}\n'
  exit 0
fi

# Skip non-git workspaces or clean working trees (no code edits made).
if ! git -C "$cwd" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  printf '{"decision":"allow"}\n'
  exit 0
fi

dirty="$(git -C "$cwd" status --porcelain 2>/dev/null || true)"
if [ -z "$dirty" ]; then
  printf '{"decision":"allow"}\n'
  exit 0
fi

# 1. Check for leftover [DEBUG-*] instrumentation in git diff
debug_hits="$(git -C "$cwd" diff -U0 -- ':!*.md' ':!*.sh' 2>/dev/null | grep -E '^\+.*\[DEBUG-' || true)"
if [ -n "$debug_hits" ]; then
  jq -n --arg r "Pre-completion gate failed: leftover [DEBUG-*] instrumentation detected in git diff. Remove all diagnostic tags and re-verify before finishing." \
    '{decision: "continue", reason: $r}'
  exit 0
fi

# 2. Run scripts/verify-floor.sh if the repository defines one
if [ -x "$cwd/scripts/verify-floor.sh" ] || [ -f "$cwd/scripts/verify-floor.sh" ]; then
  if ! floor_out="$(cd "$cwd" && bash scripts/verify-floor.sh 2>&1)"; then
    tail_out="$(printf '%s' "$floor_out" | tail -n 25)"
    jq -n --arg r "Pre-completion gate failed: scripts/verify-floor.sh exited non-zero. Fix the reported issues and re-run verification before finishing:\n${tail_out}" \
      '{decision: "continue", reason: $r}'
    exit 0
  fi
fi

printf '{"decision":"allow"}\n'
