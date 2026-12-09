#!/usr/bin/env bash
# Idempotent installer for agent-harness-kit (Antigravity + Kilo Code).
# Modes:
#   bash scripts/install-harness.sh --global
#   bash scripts/install-harness.sh --repo /path/to/repo [--git-hook]
set -euo pipefail

KIT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

usage() {
  cat <<'EOF'
Usage:
  bash scripts/install-harness.sh --global
  bash scripts/install-harness.sh --repo <target_repo_dir> [--git-hook]

Options:
  --global             Install skills, hooks, and Kilo Code commands/subagents globally:
                         - Antigravity global hooks:   ~/.gemini/config/hooks.json + hooks/
                         - Antigravity global skills:  ~/.gemini/skills/
                         - Open Agent / Kilo skills:   ~/.agents/skills/
                         - Kilo Code global commands:  ~/.config/kilo/commands/
                         - Kilo Code global subagents: ~/.config/kilo/agents/
  --repo <dir>         Bootstrap a project repository with:
                         - .agents/ (skills + Antigravity lifecycle hooks)
                         - .kilo/   (Kilo Code commands, subagents, worktree setup/run scripts)
                         - scripts/verify-floor.sh
                         - AGENTS.md (from AGENTS.md.template if AGENTS.md does not exist)
  --git-hook           With --repo, link .git/hooks/pre-commit -> ../../scripts/verify-floor.sh
  -h, --help           Show this help message
EOF
}

DO_GLOBAL=0
REPO_DIR=""
DO_GIT_HOOK=0

while [ $# -gt 0 ]; do
  case "$1" in
    --global)
      DO_GLOBAL=1
      shift
      ;;
    --repo)
      [ $# -ge 2 ] || { echo "Error: --repo requires a directory argument" >&2; exit 1; }
      REPO_DIR="$2"
      shift 2
      ;;
    --git-hook)
      DO_GIT_HOOK=1
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "Unknown option: $1" >&2
      usage >&2
      exit 1
      ;;
  esac
done

if [ "$DO_GLOBAL" -eq 0 ] && [ -z "$REPO_DIR" ]; then
  usage >&2
  exit 1
fi

install_global() {
  echo "==> Installing global harness (Antigravity + Kilo Code)..."

  # 1. Antigravity global lifecycle hooks (~/.gemini/config/)
  mkdir -p "$HOME/.gemini/config/hooks"
  cp -f "$KIT_ROOT/.agents/hooks.json" "$HOME/.gemini/config/hooks.json"
  cp -f "$KIT_ROOT/.agents/hooks/"*.sh "$HOME/.gemini/config/hooks/"
  chmod +x "$HOME/.gemini/config/hooks/"*.sh
  echo "  [ok] Antigravity global hooks -> $HOME/.gemini/config/hooks.json"

  # 2. Antigravity global skills (~/.gemini/skills/)
  mkdir -p "$HOME/.gemini/skills"
  for skill_dir in "$KIT_ROOT/.agents/skills/"*; do
    [ -d "$skill_dir" ] || continue
    name="$(basename "$skill_dir")"
    rm -rf "$HOME/.gemini/skills/$name"
    cp -R "$skill_dir" "$HOME/.gemini/skills/$name"
  done
  echo "  [ok] Antigravity global skills -> $HOME/.gemini/skills/"

  # 3. Open Agent Skills global path (~/.agents/skills/ — loaded by default in Kilo Code)
  mkdir -p "$HOME/.agents/skills"
  for skill_dir in "$KIT_ROOT/.agents/skills/"*; do
    [ -d "$skill_dir" ] || continue
    name="$(basename "$skill_dir")"
    rm -rf "$HOME/.agents/skills/$name"
    cp -R "$skill_dir" "$HOME/.agents/skills/$name"
  done
  echo "  [ok] Open Agent / Kilo global skills -> $HOME/.agents/skills/"

  # 4. Kilo Code global commands & custom subagents (~/.config/kilo/)
  mkdir -p "$HOME/.config/kilo/commands" "$HOME/.config/kilo/agents"
  cp -f "$KIT_ROOT/.kilo/commands/"*.md "$HOME/.config/kilo/commands/"
  cp -f "$KIT_ROOT/.kilo/agents/"*.md "$HOME/.config/kilo/agents/"
  echo "  [ok] Kilo Code global commands & subagents -> $HOME/.config/kilo/"
}

install_repo() {
  local target
  mkdir -p "$REPO_DIR"
  target="$(cd "$REPO_DIR" && pwd)"
  echo "==> Bootstrapping repository harness in $target..."

  mkdir -p "$target/.agents/hooks" "$target/.agents/skills" \
           "$target/.kilo/agents" "$target/.kilo/commands" \
           "$target/scripts"

  # .agents/ hooks + skills
  cp -f "$KIT_ROOT/.agents/hooks.json" "$target/.agents/hooks.json"
  cp -f "$KIT_ROOT/.agents/hooks/"*.sh "$target/.agents/hooks/"
  chmod +x "$target/.agents/hooks/"*.sh

  for skill_dir in "$KIT_ROOT/.agents/skills/"*; do
    [ -d "$skill_dir" ] || continue
    name="$(basename "$skill_dir")"
    rm -rf "$target/.agents/skills/$name"
    cp -R "$skill_dir" "$target/.agents/skills/$name"
  done

  # .kilo/ agents, commands, worktree scripts
  cp -f "$KIT_ROOT/.kilo/agents/"*.md "$target/.kilo/agents/"
  cp -f "$KIT_ROOT/.kilo/commands/"*.md "$target/.kilo/commands/"
  cp -f "$KIT_ROOT/.kilo/setup-script" "$target/.kilo/setup-script"
  cp -f "$KIT_ROOT/.kilo/run-script" "$target/.kilo/run-script"
  chmod +x "$target/.kilo/setup-script" "$target/.kilo/run-script"

  # Universal floor sensor
  cp -f "$KIT_ROOT/scripts/verify-floor.sh" "$target/scripts/verify-floor.sh"
  chmod +x "$target/scripts/verify-floor.sh"

  # Seed AGENTS.md only if absent (never clobber existing project map)
  if [ ! -f "$target/AGENTS.md" ]; then
    cp "$KIT_ROOT/AGENTS.md.template" "$target/AGENTS.md"
    echo "  [ok] Created $target/AGENTS.md from template"
  else
    echo "  [skip] Preserved existing $target/AGENTS.md"
  fi

  if [ "$DO_GIT_HOOK" -eq 1 ]; then
    if [ -d "$target/.git" ]; then
      mkdir -p "$target/.git/hooks"
      ln -sf ../../scripts/verify-floor.sh "$target/.git/hooks/pre-commit"
      echo "  [ok] Linked $target/.git/hooks/pre-commit -> ../../scripts/verify-floor.sh"
    else
      echo "  [warn] Skipping --git-hook: $target/.git directory not found"
    fi
  fi

  echo "  [ok] Repository harness installed in $target"
}

[ "$DO_GLOBAL" -eq 1 ] && install_global
[ -n "$REPO_DIR" ] && install_repo
echo "Done."
