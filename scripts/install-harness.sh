#!/usr/bin/env bash
# Cross-platform installer for agent-harness-kit (Linux, macOS, WSL/Git-Bash).
# Installs as a native Antigravity Plugin (~/.gemini/config/plugins/agent-harness-kit)
# AND installs Kilo Code global skills/commands/subagents — or bootstraps any target repository.
#
# Usage:
#   bash scripts/install-harness.sh --global
#   bash scripts/install-harness.sh --repo /path/to/repo [--git-hook]
#   curl -fsSL https://raw.githubusercontent.com/ilkeratik/agent-harness-kit/main/scripts/install-harness.sh | bash -s -- --global
set -euo pipefail

# Support curl-pipe bootstrap when run outside a cloned checkout
CLEANUP_TMP=""
trap 'if [ -n "$CLEANUP_TMP" ] && [ -d "$CLEANUP_TMP" ]; then rm -rf "$CLEANUP_TMP"; fi' EXIT

resolve_kit_root() {
  local script_path="${BASH_SOURCE[0]:-}"
  if [ -n "$script_path" ] && [ -f "$script_path" ]; then
    local candidate
    candidate="$(cd "$(dirname "$script_path")/.." && pwd)"
    if [ -f "$candidate/plugin.json" ] && [ -d "$candidate/skills" ]; then
      printf '%s\n' "$candidate"
      return 0
    fi
  fi

  CLEANUP_TMP="$(mktemp -d)"
  local repo_url="${HARNESS_REPO_URL:-https://github.com/ilkeratik/agent-harness-kit.git}"
  echo "==> Cloning $repo_url into temporary staging directory..." >&2
  if command -v gh >/dev/null 2>&1 && gh auth status >/dev/null 2>&1; then
    gh repo clone ilkeratik/agent-harness-kit "$CLEANUP_TMP/kit" -- --depth 1 >&2
  else
    git clone --depth 1 "$repo_url" "$CLEANUP_TMP/kit" >&2
  fi
  printf '%s\n' "$CLEANUP_TMP/kit"
}

usage() {
  cat <<'EOF'
Usage:
  bash scripts/install-harness.sh --global
  bash scripts/install-harness.sh --repo <target_repo_dir> [--git-hook] [--with-kgflow]

Options:
  --global             Install on your local machine for BOTH Antigravity & Kilo Code:
                         1) Antigravity Plugin:
                            - Runs `agy plugin install <kit>` if `agy` CLI is installed, AND
                            - Stages native plugin to ~/.gemini/config/plugins/agent-harness-kit/
                              (loads plugin.json, hooks.json, rules/AGENTS.md, 7 skills/, 3 agents/)
                            - Removes any stale duplicate ~/.gemini/config/hooks.json so hooks don't double-fire
                         2) Kilo Code Global:
                            - Skills    -> ~/.agents/skills/ (Open Agent Skills default)
                            - Commands  -> ~/.config/kilo/commands/
                            - Subagents -> ~/.config/kilo/agents/
  --repo <dir>         Bootstrap a project repository for Antigravity + Kilo Code + CI:
                         - .agents/skills/, .agents/agents/, .agents/hooks.json + .agents/hooks/
                         - .kilo/agents/, .kilo/commands/, .kilo/setup-script, .kilo/run-script
                         - scripts/verify-floor.sh
                         - AGENTS.md (from AGENTS.md.template if absent)
  --git-hook           With --repo, link .git/hooks/pre-commit -> ../../scripts/verify-floor.sh
  --with-kgflow        With --repo, initialize kgflow MCP config & Neo4j graph (`kgflow init --no-sync-skills`)
  -h, --help           Show this help message
EOF
}

DO_GLOBAL=0
REPO_DIR=""
DO_GIT_HOOK=0
DO_KGFLOW=0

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
    --with-kgflow)
      DO_KGFLOW=1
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

KIT_ROOT="$(resolve_kit_root)"

write_workspace_hooks_json() {
  local dest="$1"
  sed 's|\./scripts/hooks/|./hooks/|g' "$KIT_ROOT/hooks.json" > "$dest"
}

enable_plugin_in_config_json() {
  local cfg="$HOME/.gemini/config/config.json"
  mkdir -p "$(dirname "$cfg")"
  if [ ! -f "$cfg" ]; then
    cat > "$cfg" <<'JSON'
{
  "plugins": {
    "agent-harness-kit": {
      "enabled": true
    }
  }
}
JSON
  elif command -v jq >/dev/null 2>&1; then
    local tmp
    tmp="$(mktemp)"
    jq '.plugins = (.plugins // {}) | .plugins["agent-harness-kit"] = ((.plugins["agent-harness-kit"] // {}) + {"enabled": true})' "$cfg" > "$tmp" && mv "$tmp" "$cfg"
  elif command -v python3 >/dev/null 2>&1; then
    python3 - "$cfg" <<'PY'
import json, pathlib, sys
p = pathlib.Path(sys.argv[1])
data = json.loads(p.read_text(encoding="utf-8")) if p.exists() else {}
data.setdefault("plugins", {}).setdefault("agent-harness-kit", {})["enabled"] = True
p.write_text(json.dumps(data, indent=2) + "\n", encoding="utf-8")
PY
  fi
}

install_global() {
  echo "==> Installing global Antigravity Plugin + Kilo Code Harness..."

  # 1. Native Antigravity Plugin (~/.gemini/config/plugins/agent-harness-kit/)
  # Works identically across Antigravity App, Antigravity IDE, and Antigravity CLI (`agy`).
  if command -v agy >/dev/null 2>&1; then
    echo "  [agy] Detected Antigravity CLI; validating & installing plugin..."
    agy plugin validate "$KIT_ROOT" || true
    agy plugin install "$KIT_ROOT" || true
  fi

  local plugin_dest="$HOME/.gemini/config/plugins/agent-harness-kit"
  rm -rf "$plugin_dest"
  mkdir -p "$plugin_dest/scripts/hooks" "$plugin_dest/skills" "$plugin_dest/agents" "$plugin_dest/rules" "$plugin_dest/assets"

  cp -f "$KIT_ROOT/plugin.json" "$plugin_dest/plugin.json"
  cp -f "$KIT_ROOT/hooks.json" "$plugin_dest/hooks.json"
  cp -f "$KIT_ROOT/README.md" "$plugin_dest/README.md"
  cp -f "$KIT_ROOT/assets/logo.svg" "$plugin_dest/assets/logo.svg"
  cp -f "$KIT_ROOT/rules/AGENTS.md" "$plugin_dest/rules/AGENTS.md"
  cp -f "$KIT_ROOT/agents/"*.md "$plugin_dest/agents/"
  cp -f "$KIT_ROOT/scripts/hooks/"*.sh "$plugin_dest/scripts/hooks/"
  cp -f "$KIT_ROOT/scripts/verify-floor.sh" "$plugin_dest/scripts/verify-floor.sh"
  cp -f "$KIT_ROOT/scripts/triage-logs.py" "$plugin_dest/scripts/triage-logs.py"
  cp -f "$KIT_ROOT/scripts/triage-traces.py" "$plugin_dest/scripts/triage-traces.py"
  chmod +x "$plugin_dest/scripts/hooks/"*.sh "$plugin_dest/scripts/verify-floor.sh" "$plugin_dest/scripts/triage-logs.py" "$plugin_dest/scripts/triage-traces.py"

  for skill_dir in "$KIT_ROOT/skills/"*; do
    [ -d "$skill_dir" ] || continue
    cp -R "$skill_dir" "$plugin_dest/skills/$(basename "$skill_dir")"
  done

  enable_plugin_in_config_json

  # Clean up any legacy root ~/.gemini/config/hooks.json created prior to plugin migration
  # so hooks run once via the plugin rather than firing twice.
  if [ -f "$HOME/.gemini/config/hooks.json" ] && grep -q "write-scope-fence" "$HOME/.gemini/config/hooks.json" 2>/dev/null; then
    rm -f "$HOME/.gemini/config/hooks.json"
    rm -rf "$HOME/.gemini/config/hooks"
    echo "  [clean] Removed duplicate legacy ~/.gemini/config/hooks.json (now managed by plugin)"
  fi

  echo "  [ok] Antigravity Plugin installed & enabled -> $plugin_dest"

  # 2. Open Agent Skills global path (~/.agents/skills/ — auto-loaded by Kilo Code, Codex, etc.)
  mkdir -p "$HOME/.agents/skills"
  for skill_dir in "$KIT_ROOT/skills/"*; do
    [ -d "$skill_dir" ] || continue
    name="$(basename "$skill_dir")"
    rm -rf "$HOME/.agents/skills/$name"
    cp -R "$skill_dir" "$HOME/.agents/skills/$name"
  done
  echo "  [ok] Open Agent / Kilo Code global skills -> $HOME/.agents/skills/"

  # 3. Kilo Code global workflows & custom subagents (~/.config/kilo/)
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

  mkdir -p "$target/.agents/hooks" "$target/.agents/skills" "$target/.agents/agents" \
           "$target/.kilo/agents" "$target/.kilo/commands" \
           "$target/scripts"

  # Workspace .agents/ hooks, subagents, and skills
  write_workspace_hooks_json "$target/.agents/hooks.json"
  cp -f "$KIT_ROOT/scripts/hooks/"*.sh "$target/.agents/hooks/"
  chmod +x "$target/.agents/hooks/"*.sh
  cp -f "$KIT_ROOT/agents/"*.md "$target/.agents/agents/"

  for skill_dir in "$KIT_ROOT/skills/"*; do
    [ -d "$skill_dir" ] || continue
    name="$(basename "$skill_dir")"
    rm -rf "$target/.agents/skills/$name"
    cp -R "$skill_dir" "$target/.agents/skills/$name"
  done

  # Kilo Code .kilo/ agents, commands, worktree scripts
  cp -f "$KIT_ROOT/.kilo/agents/"*.md "$target/.kilo/agents/"
  cp -f "$KIT_ROOT/.kilo/commands/"*.md "$target/.kilo/commands/"
  cp -f "$KIT_ROOT/.kilo/setup-script" "$target/.kilo/setup-script"
  cp -f "$KIT_ROOT/.kilo/run-script" "$target/.kilo/run-script"
  chmod +x "$target/.kilo/setup-script" "$target/.kilo/run-script"

  # Universal floor sensor + smart log & trace triage helpers
  cp -f "$KIT_ROOT/scripts/verify-floor.sh" "$target/scripts/verify-floor.sh"
  cp -f "$KIT_ROOT/scripts/triage-logs.py" "$target/scripts/triage-logs.py"
  cp -f "$KIT_ROOT/scripts/triage-traces.py" "$target/scripts/triage-traces.py"
  chmod +x "$target/scripts/verify-floor.sh" "$target/scripts/triage-logs.py" "$target/scripts/triage-traces.py"

  # Seed AGENTS.md and .kilocodeignore only if absent
  if [ ! -f "$target/AGENTS.md" ]; then
    cp "$KIT_ROOT/AGENTS.md.template" "$target/AGENTS.md"
    echo "  [ok] Created $target/AGENTS.md from template"
  else
    echo "  [skip] Preserved existing $target/AGENTS.md"
  fi

  if [ ! -f "$target/.kilocodeignore" ] && [ -f "$KIT_ROOT/.kilocodeignore.template" ]; then
    cp "$KIT_ROOT/.kilocodeignore.template" "$target/.kilocodeignore"
    echo "  [ok] Created $target/.kilocodeignore from template"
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

  if [ "$DO_KGFLOW" -eq 1 ]; then
    if command -v kgflow >/dev/null 2>&1; then
      echo "==> Initializing kgflow MCP & Neo4j hybrid knowledge graph in $target..."
      kgflow init --project "$target" --platforms kilocode,agents --no-sync-skills || \
        echo "  [warn] kgflow init returned non-zero (is Neo4j running via docker compose up -d?)"
    else
      echo "  [warn] Skipping --with-kgflow: 'kgflow' CLI not found on PATH. Install kgflow first, then run: kgflow init --project \"$target\" --platforms kilocode,agents --no-sync-skills"
    fi
  fi

  echo "  [ok] Repository harness installed in $target"
}

[ "$DO_GLOBAL" -eq 1 ] && install_global
[ -n "$REPO_DIR" ] && install_repo
echo "Done."
