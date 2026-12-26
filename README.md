# Agent Harness Kit — Antigravity Plugin + Kilo Code Workflow Suite

A production-ready **Antigravity Plugin** and **Kilo Code Dec 2026 Harness** bundling **7 orthogonal Open Agent Skills** (incorporating scheduled agent automations with state-bookmark ledgers, fail-loud source checks, risk-tiered base-branch verification, and Dec 2026 Unhobbling practices), **4 deterministic lifecycle hooks** (vault/secret-exfiltration & governance-tamper fence, context-flood input & output masking, edit/command doom-loop circuit breaker, and pre-completion stop gate), **3 specialized subagents**, **1 ultra-lean routing rule**, **Kilo slash workflows & worktree isolation scripts**, and an **automated CI/unhobbling/eval validator**.

## Repository & Plugin Layout
```text
plugin.json                                 # Official Antigravity v1 plugin manifest ($schema validated)
hooks.json                                  # Plugin lifecycle hooks (PreToolUse, PostToolUse, Stop)
assets/
└── logo.svg                                # 1:1 square plugin icon (light/dark theme legible)
rules/
└── AGENTS.md                               # Compact (15-line) always-on routing & context-hygiene rule
agents/                                     # Antigravity plugin custom subagents
├── adversarial-reviewer.md                 # Read-only two-axis reviewer subagent
├── context-investigator.md                 # Read-only log/issue/codebase/reverse-engineering context offloader
└── slice-implementer.md                    # Fresh-context Red-Green-Refactor slice worker subagent
skills/                                     # Canonical Open Agent Skills (also linked at .agents/skills/)
├── aligning-and-planning/                  # Gate 1–4 alignment, GLOSSARY sync, PlanFence-anchored PLAN.md
├── orchestrating-agentic-workflows/        # Multi-slice wave dispatch, fresh subagents, worktrees, 4-stop loop
├── diagnosing-systematically/              # RED oracle, log/issue archaeology, reverse-engineering & 3-strike stop
├── implementing-with-tdd/                  # Simplicity ladder, deep modules, Red-Green-Refactor
├── verifying-and-reviewing/                # Computational floor + proportional adversarial review + legibility
├── retrospecting-and-authoring-skills/     # Trace audit, Harness Promotion Ladder, skill evals & GC
└── kgflow-grounded-loop/                   # Token-budgeted AST/doc graph, citation verifier, gated boosts
.kilo/                                      # Native Kilo Code 2026 workflows, subagents & worktree scripts
├── agents/                                 # @adversarial-reviewer, @context-investigator & @slice-implementer
├── commands/                               # /execute-plan, /verify-branch, /retro-harness (variant: high)
├── setup-script                            # Auto-initializes new Agent Manager git worktrees
└── run-script                              # Per-worktree isolated PORT & COMPOSE_PROJECT_NAME + verify-floor.sh
scripts/
├── hooks/                                  # 0755 hook executables (context-flood, output-mask, loop & stop guards)
├── install-harness.sh                      # macOS / Linux / WSL local & per-repo installer
├── install-harness.ps1                     # Windows PowerShell local & per-repo installer
├── triage-logs.py                          # Zero-dep smart log/JSONL deduplicator & secret-redacted crash slicer
├── triage-traces.py                        # Zero-dep session transcript friction analyzer (Trace-to-Harness sensor)
├── validate-harness.py                     # Zero-dep plugin, hook, security, worktree & skill-trigger eval suite
└── verify-floor.sh                         # Universal computational floor sensor
evals/
├── rejected-proposals.md                   # Append-only negative-knowledge ledger of cut/rejected bloat
└── trigger-eval-cases.json                 # Golden skill-trigger separation & line-budget assertions
.kilocodeignore.template                    # Prevents Kilo Code from indexing/reading lockfiles, bundles & raw logs
AGENTS.md.template                          # Lean (~40-line) root map template for target repositories
```

---

## Local Machine Installation (Antigravity App, CLI, IDE + Kilo Code)

### Option 1: Direct Antigravity CLI Plugin Install (Syncs with Antigravity App)
If you have the Antigravity CLI (`agy`) on your local machine:
```bash
# Install directly from GitHub (or clone first if private and using SSH/gh auth)
gh repo clone ilkeratik/agent-harness-kit ~/.local/src/agent-harness-kit
agy plugin validate ~/.local/src/agent-harness-kit
agy plugin install ~/.local/src/agent-harness-kit
```
*(Plugins installed in Antigravity App **Customizations** or via `agy plugin install` automatically sync across App and CLI into `~/.gemini/config/plugins/agent-harness-kit/`.)*

### Option 2: Unified Local Machine Setup (Antigravity Plugin + Kilo Code Global)
Installs **both** the Antigravity plugin (`~/.gemini/config/plugins/agent-harness-kit/` + enables it in `~/.gemini/config/config.json`) **and** Kilo Code global skills/workflows/subagents (`~/.agents/skills/` + `~/.config/kilo/`):

**macOS / Linux / WSL:**
```bash
gh repo clone ilkeratik/agent-harness-kit ~/agent-harness-kit
bash ~/agent-harness-kit/scripts/install-harness.sh --global
```

**Windows (PowerShell):**
```powershell
gh repo clone ilkeratik/agent-harness-kit "$HOME\agent-harness-kit"
powershell -ExecutionPolicy Bypass -File "$HOME\agent-harness-kit\scripts\install-harness.ps1" -Global
```

### Option 3: Per-Repository Bootstrap (Works in Cloud VMs, Local IDEs, Kilo Code & CI)
```bash
bash ~/agent-harness-kit/scripts/install-harness.sh --repo /path/to/your-project --git-hook
```

---

## Validation & CI Checks
```bash
# Run full plugin schema, hook contract, worktree port, and trigger-separation evals
python3 scripts/validate-harness.py

# Or validate with Antigravity CLI (zero errors; multi-tool .kilo/ files safely ignored)
agy plugin validate .
```

---

Built by [İlker Atik](https://ilkeratik.com).
