# Build log

Wall-clock record of how review-crew was built by one engineer orchestrating AI
coding agents. Times are local (UTC-3); commit timestamps in `git log` are the
independent check.

| Time | Wave | Who | What |
| :-- | :-- | :-- | :-- |
| 2026-12-16 21:24 | 0 | Engineer + Claude (lead) | Clock started. Plan approved (`docs/plans/2026-12-16-review-crew.md`). |
| 2026-12-16 21:25 | 0 | Claude (lead) | `rails new` (8.1.4.1, Postgres, Tailwind, Solid stack); RSpec, FactoryBot, WebMock, SimpleCov, Cuprite added. |
| 2026-12-16 21:29 | 0 | Claude (lead) | Auth generator; `ReviewRun`/`AgentStep`/`Finding` with state machine; LLM contracts (`Llm::Message/Tool/ToolCall/Response`), `UnifiedDiff`, `Agents::Tools`, deterministic `Fake` adapter; Wave 0 specs. RuboCop and Zeitwerk green. |
| 2026-12-16 21:30 | 0 | — | **Blocked:** PostgreSQL server not installed on the host; specs cannot run yet. |
| 2026-12-16 21:35 | 0 | Engineer + Claude (lead) | Switched dev DB to Docker (`compose.yaml`, Postgres 18) instead of a host install: reproducible for anyone cloning. Engineer added user to `docker` group (~4 min idle, not counted as build time). |
| 2026-12-16 21:36 | 0 | Claude (lead) | Wave 0 done: 26 specs green, RuboCop clean. |
| 2026-12-16 21:40 | 1 | Claude (lead) | Wrote 4 self-contained briefs (`docs/plans/wave-1/`), started 4 parallel Orca workers in isolated worktrees: A adapters (Codex), B agents (Claude), C live UI (Claude), D CI/README (Codex). Run `run_1d130878e8f7`. |
| 2026-12-16 21:43 | 1 | Claude (B) → lead | B done: 32 specs, suite 58/0. B reported a real parser bug in lead code (plain multi-file `diff -u`). Lead reproduced it with failing specs, rewrote `UnifiedDiff` to consume hunks by their line counts, kept hunk headers in `raw`, made `AgentStep#start!` reset failures. Suite 62/0. |
| 2026-12-16 21:44 | 1 | Codex (A) → lead | A done: Anthropic + Ollama adapters, shared HTTP error mapping with key redaction, 19 WebMock specs. Lead doubted the `anthropic-version: 2026-10-21` header; checking the official docs proved the worker right (current version; adapter sends no removed sampling params). Merged; suite 81/0, coverage 83%. |
| 2026-12-16 21:45 | 1 | Codex (D) → lead | D done: GitHub Actions test job (Postgres 18 service, Tailwind, RSpec, artifacts, least privilege), Rails 8.1 `bin/ci`, Docker-aware `bin/setup`, 85% coverage gate, README skeleton. D flagged two advisories in `image_processing`; lead removed the unused gem instead of upgrading it. `bin/ci` green in 15 s: 81 specs, 93% line coverage. |
