#!/usr/bin/env bash
# Antigravity PreToolUse hook: deterministic safety & write-scope fence.
# 1) Destructive-command guard (gstack /careful + /guard pattern):
#    - Hard-denies catastrophic shell commands (rm -rf / or ~, git push --force to main/master).
#    - Prompts user confirmation ("ask") on risky state-destroying commands (git reset --hard, git checkout -- ., DROP TABLE/DATABASE).
#    - Hard-denies `git stash` inside linked git worktrees (shared stash cross-contaminates parallel agents).
# 2) Optional directory freeze lock (.agents/.freeze): blocks file edits outside frozen path prefix during surgical debugging.
# 3) Blocks direct file edits to secrets (.env, private keys).
# 4) Blocks direct skill edits in kgflow-enabled repos (.kgflow/).
set -euo pipefail

payload="$(cat)"
tool_name="$(printf '%s' "$payload" | jq -r '.toolCall.name // ""' 2>/dev/null || true)"
cwd="$(printf '%s' "$payload" | jq -r '.cwd // ""' 2>/dev/null || true)"

if [ "$tool_name" = "run_command" ]; then
  cmd_line="$(printf '%s' "$payload" | jq -r '.toolCall.args.CommandLine // ""' 2>/dev/null || true)"
  cmd_cwd="$(printf '%s' "$payload" | jq -r '.toolCall.args.Cwd // .cwd // ""' 2>/dev/null || true)"

  # 1a. Worktree git stash guard
  if printf '%s' "$cmd_line" | grep -Eq '(^|[;&|[:space:]])git([[:space:]]+-C[[:space:]]+[^[:space:]]+)?[[:space:]]+stash([[:space:]]|$)'; then
    if [ -n "$cmd_cwd" ] && [ -f "$cmd_cwd/.git" ]; then
      jq -n --arg r "Blocked by write-scope-fence: never run 'git stash' inside a linked git worktree (.git is a worktree file). Stashes are shared across all worktrees and cross-contaminate parallel agents. Use a WIP commit ('git commit -m \"wip: ...\"') instead." \
        '{decision: "deny", reason: $r}'
      exit 0
    fi
  fi

  # 1b. Hard-deny catastrophic recursive deletes (/, /*, ~, ~/, ~/*, $HOME, ${HOME})
  if printf '%s' "$cmd_line" | grep -Eq '(^|[;&|[:space:]])rm[[:space:]]+(-[A-Za-z]*r[A-Za-z]*f|-[A-Za-z]*f[A-Za-z]*r|--recursive)[[:space:]]+(/(\*)?|~(/\*?)?|\$\{?HOME\}?(/\*?)?)([[:space:];&|]|$)'; then
    jq -n --arg r "Blocked by destructive-command guard: refusing catastrophic recursive delete on root or home directory ($cmd_line)." \
      '{decision: "deny", reason: $r}'
    exit 0
  fi

  # 1c. Hard-deny force-push to main or master
  if printf '%s' "$cmd_line" | grep -Eq '(^|[;&|[:space:]])git[[:space:]]+push[[:space:]].*(--force|-f)([[:space:]]|$)' && \
     printf '%s' "$cmd_line" | grep -Eq '([[:space:]]|:)(main|master)([[:space:];&|]|$)'; then
    jq -n --arg r "Blocked by destructive-command guard: refusing force-push to protected branch main/master ($cmd_line)." \
      '{decision: "deny", reason: $r}'
    exit 0
  fi

  # 1d. Require explicit user confirmation ("ask") on high-risk destructive operations
  if printf '%s' "$cmd_line" | grep -Eiq '(git[[:space:]]+reset[[:space:]]+--hard|git[[:space:]]+clean[[:space:]]+-[A-Za-z]*f|drop[[:space:]]+(table|database)[[:space:]])'; then
    jq -n --arg r "Destructive command detected ($cmd_line). Confirm before discarding uncommitted work or dropping data." \
      '{decision: "ask", reason: $r}'
    exit 0
  fi

  printf '{"decision":"allow"}\n'
  exit 0
fi

target="$(printf '%s' "$payload" | jq -r '.toolCall.args.TargetFile // .toolCall.args.AbsolutePath // ""' 2>/dev/null || true)"
if [ -z "$target" ]; then
  printf '{"decision":"allow"}\n'
  exit 0
fi

# 2. Optional surgical edit-freeze boundary (.agents/.freeze containing allowed path prefix relative to cwd)
if [ -n "$cwd" ] && [ -f "$cwd/.agents/.freeze" ]; then
  freeze_rel="$(head -n 1 "$cwd/.agents/.freeze" | tr -d '\r\n' || true)"
  if [ -n "$freeze_rel" ]; then
    allowed_prefix="${cwd%/}/${freeze_rel#/}"
    case "$target" in
      "$allowed_prefix"*|*/.agents/.freeze)
        ;;
      *)
        jq -n --arg r "Blocked by .agents/.freeze scope lock: edits are currently frozen to '$freeze_rel' (attempted: $target). Remove .agents/.freeze to unlock." \
          '{decision: "deny", reason: $r}'
        exit 0
        ;;
    esac
  fi
fi

base="$(basename "$target")"

# 3. Protect secret/credential files
case "$base" in
  .env|.env.*|*.pem|*.key|id_rsa|id_ed25519)
    if [ "$base" != ".env.example" ] && [ "$base" != ".env.template" ]; then
      jq -n --arg r "Blocked by write-scope-fence: refusing direct edit to sensitive file ($target). Ask the user or edit a template instead." \
        '{decision: "deny", reason: $r}'
      exit 0
    fi
    ;;
esac

# 4. Enforce kgflow gated skill boosting when .kgflow/ exists in repo
if [ -n "$cwd" ] && [ -d "$cwd/.kgflow" ]; then
  case "$target" in
    */.agents/skills/*|*/.kilocode/skills/*|*/.gemini/skills/*|*/skills/*/SKILL.md)
      jq -n --arg r "Blocked by write-scope-fence: this repo uses kgflow (.kgflow/). Stage skill updates via kg_record_lesson -> kg_propose_boost instead of editing skills directly." \
        '{decision: "deny", reason: $r}'
      exit 0
      ;;
  esac
fi

printf '{"decision":"allow"}\n'
