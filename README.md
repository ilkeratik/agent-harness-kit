# Agent Harness Kit (Antigravity + Kilo Code SOTA Agentic Workflow Edition)

A complete, SOTA 2026 harness & agentic workflow bundle combining **7 orthogonal Open Agent Skills**, **Antigravity deterministic lifecycle hooks**, **Kilo Code 2026 workflows/subagents/worktree scripts**, a **universal floor sensor**, and a **map-only `AGENTS.md` template**.

## Directory Layout
```text
.agents/
├── hooks.json                              # Antigravity deterministic lifecycle hooks
├── hooks/
│   ├── write-scope-fence.sh                # PreToolUse: blocks git stash in worktrees, .env/key edits, & direct skill edits in kgflow repos
│   ├── loop-detector.sh                    # PostToolUse: 3-strike circuit breaker on repeated edits to same file
│   └── stop-verify-gate.sh                 # Stop: pre-completion gate ([DEBUG-] scan + verify-floor.sh)
└── skills/                                 # Open Agent Skills standard (auto-loaded by BOTH Antigravity & Kilo Code)
    ├── aligning-and-planning/              # Gate 1–4 alignment, GLOSSARY sync, PlanFence-anchored PLAN.md
    ├── orchestrating-agentic-workflows/    # Multi-slice wave dispatch, fresh subagent handoffs, worktree isolation, 4-stop autonomous loop
    ├── diagnosing-systematically/          # RED oracle first, epistemic ledger, 3-strike stop
    ├── implementing-with-tdd/              # Simplicity ladder, deep modules, Red-Green-Refactor
    ├── verifying-and-reviewing/            # Computational floor + fresh-context adversarial review + runtime/UI legibility
    ├── retrospecting-and-authoring-skills/ # Trace audit, Harness Promotion Ladder, skill evals & GC
    └── kgflow-grounded-loop/               # Token-budgeted AST/doc graph, citation verifier, gated boosts
.kilo/                                      # Native Kilo Code 2026 agentic workflow & Agent Manager kit
├── agents/
│   ├── adversarial-reviewer.md             # Read-only @adversarial-reviewer custom subagent (edit/write denied)
│   └── slice-implementer.md                # Fresh-context @slice-implementer TDD worker subagent
├── commands/
│   ├── execute-plan.md                     # /execute-plan workflow (variant: high) -> runs PLAN.md end-to-end
│   ├── verify-branch.md                    # /verify-branch workflow (variant: high) -> runs two-axis branch review
│   └── retro-harness.md                    # /retro-harness workflow (variant: high) -> runs trace retro & promotion ladder
├── setup-script                            # Auto-initializes new Agent Manager git worktrees
└── run-script                              # Per-worktree isolated PORT & COMPOSE_PROJECT_NAME + verify-floor.sh (Cmd+E / Ctrl+E)
evals/
└── trigger-eval-cases.json                 # Golden skill-trigger separation & budget assertions
scripts/
├── install-harness.sh                      # One-command --global and --repo bootstrapper (Antigravity + Kilo Code)
├── validate-harness.py                     # Zero-dep CI validator (frontmatter, hook protojson contracts, worktree ports, trigger evals)
└── verify-floor.sh                         # Universal computational sensor (Antigravity, Kilo Code, Git pre-commit, CI)
AGENTS.md.template                          # Lean (~40-line) root map for any repo
```

## End-to-End Agentic Workflow Loop

```text
User Goal
  │
  ▼
1. ALIGN & PLAN (`aligning-and-planning`)
   Recon -> batch genuine forks -> sync docs/GLOSSARY.md -> persist PLAN.md (with PlanFence Base Commit & Spec Digest)
  │
  ▼
2. ORCHESTRATE WAVES (`orchestrating-agentic-workflows` | `/execute-plan`)
   Feasibility & PlanFence currency check -> commit Walking Skeleton -> dispatch fresh subagent per slice
   (parallel ONLY on disjoint Owned Files; autonomous rulings logged; hard-stop only on 4 escalation conditions)
  │
  ├──▶ Per-Slice: `implementing-with-tdd` / `diagnosing-systematically` + `scripts/verify-floor.sh` + atomic commit
  │
  ▼
3. WHOLE-BRANCH VERIFY (`verifying-and-reviewing` | `/verify-branch`)
   Full test/type/lint floor + isolated read-only `@adversarial-reviewer` + runtime/UI legibility check
  │
  ▼
4. LEARN & PROMOTE (`retrospecting-and-authoring-skills` | `/retro-harness` | `kgflow-grounded-loop`)
   Promote friction into L1 deterministic hooks/linters -> L2 skills -> L3 docs (or `kg_propose_boost`)
```

## Quick Install & Validation

```bash
# 1. Run full harness & trigger eval suite
python3 scripts/validate-harness.py

# 2. Install globally for BOTH Antigravity (~/.gemini/) and Kilo Code (~/.agents/ & ~/.config/kilo/)
bash scripts/install-harness.sh --global

# 3. Bootstrap any target repository (with optional Git pre-commit floor hook)
bash scripts/install-harness.sh --repo /path/to/your-repo --git-hook
```
