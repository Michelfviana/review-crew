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
| 2026-12-16 21:46 | 2 | Claude (lead) | Started wave 2 while C was still running (jobs touch no UI files): `ReviewRunJob` → parallel `SpecialistJob`s → `ReviewRuns::FanIn` (row lock, consolidates once) → `ConsolidateJob`; retries with backoff; one failed specialist does not sink the run. |
| 2026-12-16 21:47 | 1 | Claude (C) → lead | C done: sign up, review pages, Turbo 8 morph live updates, 48 specs. Merged. Lead slip: the wave 2 commit went in with one failing spec (rspec piped through grep hid the exit code); fixed in the next commit and the check now reads rspec's exit status. |
| 2026-12-16 21:48 | 2 | Claude (lead) | End-to-end system test with no seeded data: sample diff → real jobs and agents (fake model) → report reached via Turbo broadcasts. First version raced (job block closed before the server enqueued); fixed, 3/3 green. `bin/ci` green: 111 specs, 96% line coverage, 17.6 s. |
| 2026-12-16 21:49 | 2 | Claude (lead) | Closed C's open points: password minimum moved into `User` (covers resets too); paid providers selectable only when configured (`Llm.available_providers`, validated on create). 117 specs green. |
| 2026-12-16 21:51 | 3 | Claude (lead) | `orchestration-gate --security`: gitleaks hit was bootsnap cache in git-ignored `tmp/` (history clean, scoped via `.gitleaks.toml`); 2 Semgrep redirect hits triaged as false positives (annotated with reasons); actions pinned to commit SHAs; Dependabot 7-day cooldown. Gate 3/3 scanners pass. |
| 2026-12-16 21:53 | 3 | Codex (review) → lead | Cross-model review (read-only): 2 high, 12 medium, 3 low, saved verbatim in `docs/reviews/`. Engineer chose 3 parallel fix workers. |
| 2026-12-16 21:55 | 3 | Claude (lead) | Briefs F1 flow (Claude), F2 auth (Codex), F3 adapters/deploy (Codex) with disjoint file ownership. |
| 2026-12-16 22:01 | 3 | Claude (F1) → lead | F1 done: token budget reserved under a row lock, retries stay non-terminal, stuck-run recovery job, duplicate-delivery claims, tool argument validation, size limits; regression spec per item. Merged; suite 154/0. |
| 2026-12-16 22:03 | 3 | Codex (F2) → lead | F2 done: paid providers need an explicit grant plus daily token caps (advisory lock), reset token out of the URL path, diff/token log filtering, session-scoped cable, owner-authorized streams. Merged; schema regenerated from both migrations; suite 178/0, 98% line coverage. |
| 2026-12-16 22:03 | 3 | Ollama (real run) | First real local-model run (`ornith-1.5:9b`, desktop GPU): planner 25 s, 4 specialists 100–199 s in parallel, 17 real findings incl. an access-control regression the fake rules miss. The reviewer then failed: its report hit the 2,048-token output cap on every turn (10 × 2,048 tokens) and came back as cut-off JSON. The run failed cleanly with the reason shown. Real-model bug found; fix queued after F3. |
