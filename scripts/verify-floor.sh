#!/usr/bin/env bash
# Universal computational floor sensor (Antigravity, Kilo Code, Git pre-commit, CI).
# Fast, deterministic checks with LLM-optimized remediation messages.
set -euo pipefail

fail=0

if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  if git rev-parse --verify HEAD >/dev/null 2>&1; then
    diff_args=(diff HEAD -U0)
  else
    diff_args=(diff --cached -U0)
  fi

  # 1. Zero leftover [DEBUG-*] instrumentation in staged, unstaged, or untracked files
  debug_hits="$(git "${diff_args[@]}" -- ':!*.md' ':!scripts/verify-floor.sh' ':!scripts/validate-harness.py' ':!scripts/hooks/*' ':!.agents/hooks/*' 2>/dev/null | grep -E '^\+.*\[DEBUG-' || true)"
  untracked_files=()
  while IFS= read -r uf; do
    [ -n "$uf" ] || continue
    case "$uf" in
      *.md|scripts/verify-floor.sh|scripts/validate-harness.py|scripts/hooks/*|.agents/hooks/*) continue ;;
    esac
    [ -f "$uf" ] && untracked_files+=("$uf")
  done < <(git ls-files --others --exclude-standard 2>/dev/null || true)

  if [ "${#untracked_files[@]}" -gt 0 ]; then
    untracked_debug="$(grep -HnE '\[DEBUG-' "${untracked_files[@]}" 2>/dev/null || true)"
    [ -n "$untracked_debug" ] && debug_hits="${debug_hits}${debug_hits:+$'\n'}${untracked_debug}"
  fi

  if [ -n "$debug_hits" ]; then
    echo "FAIL [debug-tags]: Leftover [DEBUG-*] instrumentation found in working tree:"
    echo "$debug_hits" | head -n 5
    echo "  FIX: Remove all temporary [DEBUG-*] logs and re-run bash scripts/verify-floor.sh."
    fail=1
  fi

  # 2. Zero newly introduced type/lint suppressions without justification
  supp_hits="$(git "${diff_args[@]}" -- ':!*.md' ':!scripts/verify-floor.sh' ':!scripts/validate-harness.py' ':!scripts/hooks/*' ':!.agents/hooks/*' 2>/dev/null | grep -E '^\+.*(@ts-ignore|@ts-nocheck|eslint-disable|# type: ignore|# noqa)' || true)"
  if [ "${#untracked_files[@]}" -gt 0 ]; then
    untracked_supp="$(grep -HnE '(@ts-ignore|@ts-nocheck|eslint-disable|# type: ignore|# noqa)' "${untracked_files[@]}" 2>/dev/null || true)"
    [ -n "$untracked_supp" ] && supp_hits="${supp_hits}${supp_hits:+$'\n'}${untracked_supp}"
  fi

  if [ -n "$supp_hits" ]; then
    echo "FAIL [suppressions]: Newly added lint/type suppression detected in working tree:"
    echo "$supp_hits" | head -n 5
    echo "  FIX: Resolve the underlying type/lint issue instead of suppressing it (or document explicit waiver if required by CONSTRAINTS.md)."
    fail=1
  fi
fi

# 3. Auto-detect and run fast repo validation menu if present
if [ -f "package.json" ]; then
  if jq -e '.scripts.typecheck' package.json >/dev/null 2>&1; then
    npm run --silent typecheck || fail=1
  fi
  if jq -e '.scripts.lint' package.json >/dev/null 2>&1; then
    npm run --silent lint || fail=1
  fi
elif [ -f "pyproject.toml" ] && command -v ruff >/dev/null 2>&1; then
  ruff check . || fail=1
elif [ -f "go.mod" ] && command -v go >/dev/null 2>&1; then
  go vet ./... || fail=1
fi

# 4. Run harness & skill eval suite when present in repo
if [ -f "scripts/validate-harness.py" ] && command -v python3 >/dev/null 2>&1; then
  python3 scripts/validate-harness.py || fail=1
fi

# 5. Verify modified PLAN.md against kgflow graph when .kgflow/ and live Neo4j are available
if [ -d ".kgflow" ] && [ -f "PLAN.md" ] && command -v kgflow >/dev/null 2>&1; then
  if git rev-parse --is-inside-work-tree >/dev/null 2>&1 && git diff --name-only HEAD -- PLAN.md 2>/dev/null | grep -q '^PLAN\.md$'; then
    if kgflow stats >/dev/null 2>&1; then
      if ! kgflow verify PLAN.md --no-grounding; then
        echo "FAIL [kgflow-plan]: PLAN.md failed kgflow verification (hallucinated path/symbol or rule violation)."
        echo "  FIX: Fix cited paths/symbols in PLAN.md or run 'kgflow ingest' if files were newly added."
        fail=1
      fi
    fi
  fi
fi

if [ "$fail" -ne 0 ]; then
  echo "verify-floor: FAILED"
  exit 1
fi

echo "verify-floor: OK"
