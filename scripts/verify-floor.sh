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

  # 1. Zero leftover [DEBUG-xxxx] instrumentation in staged, unstaged, or untracked files (ignores literal [DEBUG-*] doc placeholders)
  debug_hits="$(git "${diff_args[@]}" -- ':!*.md' ':!scripts/verify-floor.sh' ':!scripts/validate-harness.py' ':!scripts/hooks/*' ':!.agents/hooks/*' 2>/dev/null | grep -E '^\+.*\[DEBUG-[A-Za-z0-9_-]' || true)"
  untracked_files=()
  while IFS= read -r uf; do
    [ -n "$uf" ] || continue
    case "$uf" in
      *.md|scripts/verify-floor.sh|scripts/validate-harness.py|scripts/hooks/*|.agents/hooks/*) continue ;;
    esac
    [ -f "$uf" ] && untracked_files+=("$uf")
  done < <(git ls-files --others --exclude-standard 2>/dev/null || true)

  if [ "${#untracked_files[@]}" -gt 0 ]; then
    untracked_debug="$(grep -HnE '\[DEBUG-[A-Za-z0-9_-]' "${untracked_files[@]}" 2>/dev/null || true)"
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

  # 2b. Base-branch verifier-integrity check: block newly skipped/disabled tests without explicit waiver:
  # Portable POSIX ERE boundaries prevent false positives on conditional @pytest.mark.skipif / @unittest.skipIf.
  skip_pat='(@pytest\.mark\.skip($|[^[:alnum:]_])|(^|[^[:alnum:]_])pytest\.skip[[:space:]]*\(|@unittest\.skip($|[^[:alnum:]_])|(^|[^[:alnum:]_])(it|test|describe)\.skip[[:space:]]*\(|(^|[^[:alnum:]_])(xit|xdescribe)[[:space:]]*\()'
  skip_hits="$(git "${diff_args[@]}" -- ':!*.md' ':!scripts/verify-floor.sh' ':!scripts/validate-harness.py' ':!scripts/hooks/*' ':!.agents/hooks/*' 2>/dev/null | grep -E '^\+' | grep -E "$skip_pat" | grep -vi 'waiver:' || true)"
  if [ "${#untracked_files[@]}" -gt 0 ]; then
    untracked_skip="$(grep -HnE "$skip_pat" "${untracked_files[@]}" 2>/dev/null | grep -vi 'waiver:' || true)"
    [ -n "$untracked_skip" ] && skip_hits="${skip_hits}${skip_hits:+$'\n'}${untracked_skip}"
  fi

  if [ -n "$skip_hits" ]; then
    echo "FAIL [verifier-weakening]: Newly skipped or disabled test detected (never weaken the verifier to turn red green):"
    echo "$skip_hits" | head -n 5
    echo "  FIX: Fix the failing behavior instead of skipping the test (or document 'waiver: <reason>' if intentionally deferred)."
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

# 6. Deterministic diff risk-tier classification stamp (Claude Approvals risk-based review routing)
risk_tier="LOW"
changed_count=0
if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  changed_paths="$({ git diff --name-only HEAD 2>/dev/null || true; git ls-files --others --exclude-standard 2>/dev/null || true; } | sort -u | sed '/^$/d')"
  if [ -n "$changed_paths" ]; then
    changed_count="$(printf '%s\n' "$changed_paths" | wc -l | tr -d ' ')"
    if printf '%s\n' "$changed_paths" | grep -Eiq '(auth|billing|security|crypto|schema|migration|hooks|CONSTRAINTS\.md|plugin\.json|mcp|settings\.json|verify-floor\.sh)'; then
      risk_tier="HIGH"
    elif [ "$changed_count" -ge 4 ] || printf '%s\n' "$changed_paths" | grep -Eq '^(src|app|lib|server|pkg)/'; then
      risk_tier="MEDIUM"
    fi
  fi
fi

echo "verify-floor: OK [risk=${risk_tier}, changed=${changed_count}]"
