#!/usr/bin/env bash
# Antigravity PreToolUse hook: deterministic write-scope & worktree safety fence.
# 1) Blocks `git stash` inside linked git worktrees (shared stash cross-contaminates parallel agents).
# 2) Blocks direct file edits to secrets (.env, keys).
# 3) Blocks direct skill edits in kgflow-enabled repos (.kgflow/).
set -euo pipefail

payload="$(cat)"
tool_name="$(printf '%s' "$payload" | jq -r '.toolCall.name // ""' 2>/dev/null || true)"
cwd="$(printf '%s' "$payload" | jq -r '.cwd // ""' 2>/dev/null || true)"

if [ "$tool_name" = "run_command" ]; then
  cmd_line="$(printf '%s' "$payload" | jq -r '.toolCall.args.CommandLine // ""' 2>/dev/null || true)"
  cmd_cwd="$(printf '%s' "$payload" | jq -r '.toolCall.args.Cwd // .cwd // ""' 2>/dev/null || true)"
  if printf '%s' "$cmd_line" | grep -Eq '(^|[;&|[:space:]])git([[:space:]]+-C[[:space:]]+[^[:space:]]+)?[[:space:]]+stash([[:space:]]|$)'; then
    if [ -n "$cmd_cwd" ] && [ -f "$cmd_cwd/.git" ]; then
      jq -n --arg r "Blocked by write-scope-fence: never run 'git stash' inside a linked git worktree (.git is a worktree file). Stashes are shared across all worktrees and cross-contaminate parallel agents. Use a WIP commit ('git commit -m \"wip: ...\"') instead." \
        '{decision: "deny", reason: $r}'
      exit 0
    fi
  fi
  printf '{"decision":"allow"}\n'
  exit 0
fi

target="$(printf '%s' "$payload" | jq -r '.toolCall.args.TargetFile // .toolCall.args.AbsolutePath // ""' 2>/dev/null || true)"
if [ -z "$target" ]; then
  printf '{"decision":"allow"}\n'
  exit 0
fi

base="$(basename "$target")"

# 1. Protect secret/credential files
case "$base" in
  .env|.env.*|*.pem|*.key|id_rsa|id_ed25519)
    if [ "$base" != ".env.example" ] && [ "$base" != ".env.template" ]; then
      jq -n --arg r "Blocked by write-scope-fence: refusing direct edit to sensitive file ($target). Ask the user or edit a template instead." \
        '{decision: "deny", reason: $r}'
      exit 0
    fi
    ;;
esac

# 2. Enforce kgflow gated skill boosting when .kgflow/ exists in repo
if [ -n "$cwd" ] && [ -d "$cwd/.kgflow" ]; then
  case "$target" in
    */.agents/skills/*|*/.kilocode/skills/*|*/.gemini/skills/*)
      jq -n --arg r "Blocked by write-scope-fence: this repo uses kgflow (.kgflow/). Stage skill updates via kg_record_lesson -> kg_propose_boost instead of editing skills directly." \
        '{decision: "deny", reason: $r}'
      exit 0
      ;;
  esac
fi

printf '{"decision":"allow"}\n'
