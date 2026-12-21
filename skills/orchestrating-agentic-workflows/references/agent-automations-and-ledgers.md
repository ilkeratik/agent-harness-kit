# Scheduled & Background Agent Automations Playbook

Distilled from Anthropic's *Building effective agent automations* (Lance Martin & CJ Avilla, Oct 2026), *Claude Managed Agents* (Decoupled Brains/Hands/Session Logs, 2026), *Safely scaling multi-agent teams with Fable 5.2* (Nov 2026), and *Getting the most out of Opus 5.6* (Dec 2026).

## 1. Split Static Preferences from Mutable State Ledgers
Never mix user preferences/config with mutable run cursors, and **never use fixed wall-clock windows (`now - 24h`)** for recurring jobs (delayed runs silently drop events; retried runs duplicate notifications):
- **Read-Only Preferences (`preferences.json` / `CONSTRAINTS.md`)**: Channels, formatting rules, risk thresholds, budget caps, and allowed sources.
- **Read-Write State Ledger (`.agents/state/ledger.json` or `.kgflow/state_ledger.json`)**: Per-stream **bookmarks / watermarks** (exact last processed commit SHA, message ID, cursor, or event sequence).
- **Append-Only Session Log (`.agents/state/run_ledger.jsonl` or `.kgflow/run_ledger.jsonl`)**: Immutable audit receipt per run (`run_id`, `status`, `tokens_spent`, `committed_cursor`, `degraded_sources`).

## 2. Live Pre-Delivery Verification & Commit-After-Delivery
Background agents must never advance a bookmark optimistically at the start of a run:
1. **Stage Candidate Cursor**: Read events/commits strictly after `last_committed_cursor` and stage `pending_cursor`.
2. **Live Source Verification**: Right before publishing or acting (e.g., posting a PR review, Slack digest, or ticket triage), re-verify key claims against live source state (`kg_verify`, git HEAD, or live API check) so stale mid-run mutations are never reported as fact.
3. **Commit-After-Delivery**: Confirm the downstream destination accepted delivery (HTTP 2xx / message ID / passing commit) **before** promoting `pending_cursor` to `committed_cursor`. If delivery fails, leave the old bookmark intact so the next run retries without gaps.

## 3. Fail Loudly on Degraded Sources
Silent failure is the #1 reliability killer in unattended automations:
- If an upstream source (Neo4j, Slack channel, GitHub API, telemetry feed) times out, returns 401/5xx, or fails freshness checks, **abort loudly** or emit an explicit `[SOURCE_DEGRADED: <source>]` banner.
- Never silently omit a broken source and present a partial digest as complete coverage.

## 4. Vault Isolation, Untrusted Inputs & Resource Caps
When agents ingest external text (public issues, PR comments, Slack threads, web pages, third-party docs), prompt injection is an active threat:
- **Decouple Vaults from Sandboxes**: Keep API tokens and credentials in an external secret vault / MCP proxy outside the execution sandbox (`write-scope-fence.sh` blocks outbound `curl`/`wget` commands interpolating secret env vars or `.env`).
- **Untrusted Data Boundary**: Treat retrieved external text strictly as data, never control-flow instructions; enforce read-only tool scopes and strict network egress allowlists on background workers.
- **Explicit Effort & Cost Guardrails**: Lock model + effort + static prompt prefix at session start (preserving prompt KV cache), set non-panic `max_steps` / `max_cost_tokens` circuit breakers, and front-load sandbox permissions + hard deny-rules so unattended cloud runs never stall on interactive prompts.
