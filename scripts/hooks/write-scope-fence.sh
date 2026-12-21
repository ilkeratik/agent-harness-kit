#!/usr/bin/env bash
# Antigravity PreToolUse hook: deterministic safety, context-flood guard & write-scope fence.
# 1) Destructive-command guard (gstack /careful + /guard pattern):
#    - Hard-denies catastrophic shell commands (rm -rf / or ~, git push --force to main/master).
#    - Prompts user confirmation ("ask") on risky state-destroying commands (git reset --hard, git clean -f, DROP TABLE/DATABASE).
#    - Hard-denies `git stash` inside linked git worktrees (shared stash cross-contaminates parallel agents).
# 2) Context-flood & big-file guard (2026 SOTA context-hygiene sensor):
#    - Blocks unbounded shell dumps (`cat`/`head`/`tail` without tight bounds on >128KB or >500-line files, lockfiles, minified bundles, or raw logs).
#    - Blocks unbounded `docker logs` / `kubectl logs` / `journalctl` without `--tail` or `-n`.
#    - Blocks blind whole-file `view_file` calls (missing StartLine/EndLine) on large files (>500 lines or >100KB) or generated/lock/log artifacts, returning exact remediation commands (`rg -n`, `tail -n 120`, `StartLine`/`EndLine`).
# 3) Optional directory freeze lock (.agents/.freeze): blocks file edits outside frozen path prefix during surgical debugging.
# 4) Blocks direct file edits to secrets (.env, private keys) and direct skill edits in kgflow-enabled repos (.kgflow/).
set -euo pipefail

MAX_WHOLE_VIEW_BYTES="${MAX_WHOLE_VIEW_BYTES:-102400}"
MAX_WHOLE_VIEW_LINES="${MAX_WHOLE_VIEW_LINES:-500}"

payload="$(cat)"
tool_name="$(printf '%s' "$payload" | jq -r '.toolCall.name // ""' 2>/dev/null || true)"
cwd="$(printf '%s' "$payload" | jq -r '.cwd // ""' 2>/dev/null || true)"

# ---------------------------------------------------------------------------
# A. view_file: Context-budget guard against blind whole-file loads
# ---------------------------------------------------------------------------
if [ "$tool_name" = "view_file" ]; then
  vpath="$(printf '%s' "$payload" | jq -r '.toolCall.args.AbsolutePath // ""' 2>/dev/null || true)"
  sline="$(printf '%s' "$payload" | jq -r '.toolCall.args.StartLine // ""' 2>/dev/null || true)"
  eline="$(printf '%s' "$payload" | jq -r '.toolCall.args.EndLine // ""' 2>/dev/null || true)"

  if [ -n "$vpath" ] && [ -f "$vpath" ]; then
    vbase="$(basename "$vpath")"
    # Block blind whole-file reads of lockfiles, minified bundles, sourcemaps, or raw logs
    if [ -z "$sline" ] && [ -z "$eline" ]; then
      case "$vbase" in
        package-lock.json|pnpm-lock.yaml|yarn.lock|Cargo.lock|poetry.lock|uv.lock|composer.lock|*.min.js|*.min.css|*.map|*.har)
          jq -n --arg r "Blocked by context-budget guard: '$vbase' is a lockfile/minified/archive artifact. Do not load it whole into context; query specific entries with 'rg -n <pattern> $vpath' or 'jq' instead." \
            '{decision: "deny", reason: $r}'
          exit 0
          ;;
      esac

      # Skip binary formats supported natively by view_file (images, pdf, audio, video)
      case "${vbase##*.}" in
        png|PNG|jpg|JPG|jpeg|JPEG|gif|GIF|webp|WEBP|pdf|PDF|mp4|MP4|mp3|MP3|wav|WAV)
          printf '{"decision":"allow"}\n'
          exit 0
          ;;
      esac

      fsize="$(wc -c < "$vpath" 2>/dev/null || echo 0)"
      flines="$(wc -l < "$vpath" 2>/dev/null || echo 0)"
      if [ "$fsize" -gt "$MAX_WHOLE_VIEW_BYTES" ] || [ "$flines" -gt "$MAX_WHOLE_VIEW_LINES" ]; then
        kg_hint=""
        if [ -n "$cwd" ] && [ -d "$cwd/.kgflow" ]; then
          kg_hint="Use kgflow first ('kg_context' or 'kg_query' with mode='symbol') to avoid loading raw files; otherwise "
        fi
        jq -n --arg r "Blocked by context-budget guard: '$vpath' is large (${flines} lines, ${fsize} bytes). ${kg_hint}Locate exact lines first with 'rg -n <symbol_or_error> $vpath' (or delegate broad exploration to a read-only subagent), then call view_file with a targeted StartLine and EndLine window (<= 200 lines)." \
          '{decision: "deny", reason: $r}'
        exit 0
      fi
    elif [ -n "$sline" ] && [ -n "$eline" ]; then
      span=$((eline - sline + 1))
      if [ "$span" -gt "$MAX_WHOLE_VIEW_LINES" ]; then
        jq -n --arg r "Blocked by context-budget guard: requested line span (${span} lines) exceeds ${MAX_WHOLE_VIEW_LINES}-line window budget. Narrow StartLine..EndLine around the target symbol using 'rg -n' first." \
          '{decision: "deny", reason: $r}'
        exit 0
      fi
    fi
  fi

  printf '{"decision":"allow"}\n'
  exit 0
fi

# ---------------------------------------------------------------------------
# B. run_command: Destructive-command + Context-flood shell guards
# ---------------------------------------------------------------------------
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

  # 1e. Vault & secret-exfiltration boundary guard (Building Effective Agent Automations)
  if printf '%s' "$cmd_line" | grep -Eq '(^|[;&|[:space:]])(curl|wget|nc|netcat|scp|rsync)([[:space:]]|$)'; then
    if printf '%s' "$cmd_line" | grep -Eq '(\$\{?(ANTHROPIC|OPENAI|OPENROUTER|GEMINI|GITHUB|AWS)_[A-Z0-9_]*(KEY|TOKEN|SECRET)\}?|(~|\$\{?HOME\}?)/\.(ssh|aws)(/|[[:space:];&|"'\'']|$)|(@|--post-file[=[:space:]]+|<[[:space:]]*)([^[:space:]]*/)?\.env([.[:space:];&|"'\'']|$)|(^|[;&|[:space:]])cat[[:space:]]+([^|]*/)?\.env([.[:space:]]|[[:space:]]*\|))'; then
      jq -n --arg r "Blocked by vault-boundary guard: refusing network command that interpolates or uploads credentials/secrets ($cmd_line). Keep credentials isolated outside outbound shell payloads." \
        '{decision: "deny", reason: $r}'
      exit 0
    fi
  fi

  # 1f. Shell judge-tamper confirmation (prevent silent shell overwrite/removal of verification hooks or constraints)
  if printf '%s' "$cmd_line" | grep -Eq '(>|>>|[[:space:]]tee[[:space:]]|sed[[:space:]]+-i|perl[[:space:]]+-i|(^|[;&|[:space:]])(rm|mv|cp|chmod)[[:space:]])' && \
     printf '%s' "$cmd_line" | grep -Eq '(^|[[:space:]/\"'\''])(CONSTRAINTS\.md|verify-floor\.sh|hooks\.json|scripts/hooks/|\.agents/hooks/|\.claude/settings(\.local)?\.json)([[:space:]\"'\'';&|]|$)'; then
    jq -n --arg r "Governance/verifier shell modification detected ($cmd_line). Confirm before altering repository deny-rules, constraints, or verification hooks." \
      '{decision: "ask", reason: $r}'
    exit 0
  fi

  # 2a. Block unbounded container/system log dumps without --tail / -n / pipe filter
  if printf '%s' "$cmd_line" | grep -Eq '(^|[;&|[:space:]])(docker([[:space:]]+compose)?[[:space:]]+logs|kubectl[[:space:]]+logs|journalctl)([[:space:]]|$)'; then
    if ! printf '%s' "$cmd_line" | grep -Eq '(--tail([=[:space:]][0-9]+)?|-n[[:space:]]*[0-9]+|\|[[:space:]]*(head|tail|rg|grep|awk|jq))'; then
      jq -n --arg r "Blocked by context-budget guard: unbounded log dump ($cmd_line) can flood context. Bound output with '--tail 150' / '-n 150' or pipe through 'rg -C 5 \"ERROR|Exception|panic\"'." \
        '{decision: "deny", reason: $r}'
      exit 0
    fi
  fi

  # 2b. Block raw unfiltered `cat <file>` on huge files (>100KB / >500 lines), lockfiles, or logs
  # (Allows `cat <<EOF`, `cat a > b`, and `cat file | jq/head/tail/rg` pipelines)
  if printf '%s' "$cmd_line" | grep -Eq '^[[:space:]]*cat[[:space:]]+[^|<>;]+$'; then
    for tok in $cmd_line; do
      [ "$tok" = "cat" ] && continue
      case "$tok" in -*) continue ;; esac
      cand="$tok"
      if [ -n "$cmd_cwd" ] && [ ! -f "$cand" ] && [ -f "$cmd_cwd/$cand" ]; then
        cand="$cmd_cwd/$cand"
      fi
      if [ -f "$cand" ]; then
        csize="$(wc -c < "$cand" 2>/dev/null || echo 0)"
        clines="$(wc -l < "$cand" 2>/dev/null || echo 0)"
        if [ "$csize" -gt "$MAX_WHOLE_VIEW_BYTES" ] || [ "$clines" -gt "$MAX_WHOLE_VIEW_LINES" ]; then
          jq -n --arg r "Blocked by context-budget guard: 'cat $tok' would dump ${clines} lines (${csize} bytes) into context. Slice smartly instead: 'rg -n -C 5 <pattern> $tok', 'tail -n 120 $tok', 'sed -n \"START,ENDp\" $tok', or 'jq' for JSON/JSONL." \
            '{decision: "deny", reason: $r}'
          exit 0
        fi
      fi
    done
  fi

  printf '{"decision":"allow"}\n'
  exit 0
fi

# ---------------------------------------------------------------------------
# C. File-write tools: Freeze lock, secrets fence, and kgflow boost gate
# ---------------------------------------------------------------------------
target="$(printf '%s' "$payload" | jq -r '.toolCall.args.TargetFile // .toolCall.args.AbsolutePath // ""' 2>/dev/null || true)"
if [ -z "$target" ]; then
  printf '{"decision":"allow"}\n'
  exit 0
fi

# 3. Optional surgical edit-freeze boundary (.agents/.freeze containing allowed path prefix relative to cwd)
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

# 4. Protect secret/credential files
case "$base" in
  .env|.env.*|*.pem|*.key|id_rsa|id_ed25519)
    if [ "$base" != ".env.example" ] && [ "$base" != ".env.template" ]; then
      jq -n --arg r "Blocked by write-scope-fence: refusing direct edit to sensitive file ($target). Ask the user or edit a template instead." \
        '{decision: "deny", reason: $r}'
      exit 0
    fi
    ;;
esac

# 4b. Verifier & governance integrity gate ("never let the diff silently edit its own judge")
case "$target" in
  */CONSTRAINTS.md|CONSTRAINTS.md|*/verify-floor.sh|verify-floor.sh|*/hooks.json|hooks.json|*/scripts/hooks/*|scripts/hooks/*|*/.agents/hooks/*|.agents/hooks/*|*/.claude/settings.json|.claude/settings.json|*/.claude/settings.local.json|.claude/settings.local.json)
    jq -n --arg r "Governance/verifier modification detected ($target). Confirm before altering repository deny-rules, constraints, or verification hooks." \
      '{decision: "ask", reason: $r}'
    exit 0
    ;;
esac

# 5. Enforce kgflow gated skill boosting when .kgflow/ exists in repo
if [ -n "$cwd" ] && [ -d "$cwd/.kgflow" ]; then
  case "$target" in
    */.agents/skills/*|*/.kilo/skills/*|*/.kilocode/skills/*|*/.gemini/skills/*|*/skills/*/SKILL.md)
      jq -n --arg r "Blocked by write-scope-fence: this repo uses kgflow (.kgflow/). Stage skill updates via kg_learn(action='record' -> 'propose') instead of editing skills directly." \
        '{decision: "deny", reason: $r}'
      exit 0
      ;;
  esac
fi

printf '{"decision":"allow"}\n'
