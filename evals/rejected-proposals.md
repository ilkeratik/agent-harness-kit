# Rejected Skill & Harness Proposals

Append-only ledger modeled on `garrytan/gstack` (`cut-skills.md`) and `addyosmani/agent-skills` (`skill-impact.md`).
A skill or rule stays **only** while it beats a plain prompt without inflating cost/steps. Record rejected or pruned ideas here so future sessions never re-introduce bloat.

| Date | Proposal / Skill | Why Rejected or Cut (Evidence / Benchmark) |
| :--- | :--- | :--- |
| 2026-12-10 | Monolithic auto-generated `AGENTS.md` (`/init` dump) | ETH Zurich / LogicStar.ai (`arXiv:2602.11988`): reduced task success ~3% and increased token cost >20%. Keep `AGENTS.md` <= ~100 lines as a map. |
| 2026-12-10 | Standalone OWASP/STRIDE `/cso` security-checklist skill | `gstack-evals` (`GEVA-589`, Nov 2026): plain security audit prompt + adversarial `/review` caught more real advisories (-7.8 to -11.5 pts with rigid checklist). Folded boundary checks into `verifying-and-reviewing`. |
| 2026-12-10 | Verbose multi-page debugging ceremony without fast `RED` escape hatch | `gstack-evals` (`GEVA-380`, Nov 2026): un-gated prose debugging raised cost +43% for +2.8 pts noise. Kept `diagnosing-systematically` lean (59 lines) and anchored on a 30-second deterministic `RED` command first. |
| 2026-12-10 | 25–400 micro-skills catalog (`ECC` / `claude-skills` style) | Degrades shared-pool trigger precision in Kilo Code and burns startup context tokens. Capped core suite at **7 orthogonal skills** verified by `evals/trigger-eval-cases.json`. |
