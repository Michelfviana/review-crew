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
| 2026-12-16 22:03 | 3 | Ollama (real run) | First real local-model run (`ornith-1.5:9b`, desktop GPU): planner 25 s, 4 specialists 100–199 s in parallel, 17 real findings incl. an access-control regression the fake rules miss. The reviewer then failed after 397 s: llama-server could not parse its `submit_report` arguments ("unexpected end of JSON input"), most likely output cut at the 2,048-token cap. The old code marked the step failed on that first retryable error (the bug F1 had just fixed); the retry, already on the merged F1 code, ended the run cleanly with the reason shown. Lead first logged a wrong cause ("10 × 2,048 tokens") and corrected it from the job log. Fix queued after F3. |
| 2026-12-16 22:05 | 3 | Codex (F3) → lead | F3 done: generic provider errors (nothing echoed from the request), type-checked provider replies, Git-quoted diff paths, HTTPS reset mail with configurable SMTP, Solid Queue inside the production container. Merged; `bin/ci` green: 207 specs, 98% line coverage, 19 s. |
| 2026-12-16 22:09 | 3 | Claude (lead) | Reproduced the Ollama reviewer failure against the local model: it spent all 2,048 output tokens thinking (`done_reason=length`, no tool call). With 8,192 tokens of room the same request returned a valid report. Fix: output headroom for local thinking models, spec first. |
| 2026-12-16 22:10 | 3 | Claude (lead) | Sent the re-review to the same Codex reviewer that wrote the original findings (follow-up dispatch, read-only). Security gate on `main`: 3/3 scanners pass. |
| 2026-12-16 22:12 | 3 | Codex (re-review) → lead | 8 findings fixed, 8 partly fixed; 1 new high, introduced by the lead's own Ollama fix: reservations still assumed 2,048 output tokens while Ollama could generate 10,240. Saved verbatim in `docs/reviews/`. Engineer chose a short solo round and to document the rest. |
| 2026-12-16 22:14 | 3 | Ollama (real run) | Second real run, through the UI on the local model: completed in 4 min 14 s, 33,087 tokens, 15 findings consolidated to 10 (SQL injection, `eval` RCE, mass assignment, N+1, access-control regression). The reviewer produced 4,244 output tokens, which the old 2,048 cap would have cut off. Screenshot in `docs/screenshots/`. |
| 2026-12-16 22:16 | 3 | Claude (lead) | Short fix round, a regression spec each: reservations use the provider's real output ceiling (`Llm.output_ceiling`); timeouts and malformed successes count the hold as spent; run refreshes moved to an internal stream no page signs; configurable verified mail sender. `bin/ci` green: 211 specs, 98% line coverage, 19.5 s. |
| 2026-12-16 22:18 | 4 | Claude (lead) | Wave 4: README with the real Ollama report screenshot, highlights, how it was built, known limitations (open re-review items). `PROGRESS.md` updated. **Clock stopped. Waiting for the engineer's review before any push.** |

## Totals

- **Wall clock:** 21:24 → 22:18, 54 minutes (includes a 4-minute pause for Docker group setup).
- **Agents:** 1 lead (Claude) plus 9 Orca dispatches: Claude ×3 (B, C, F1), Codex ×6 (A, D, review, F2, F3, re-review).
- **Result:** 211 specs, 98% line coverage, `bin/ci` about 20 s; RuboCop, Brakeman, bundler-audit, importmap audit, gitleaks, OSV-Scanner, Semgrep all clean.
- **Reviews:** 17 findings in the first cross-model review, 6 new confirmed ones in the re-review; fixed or documented as known limitations in the README.
- **Real-model runs:** 2 on local Ollama: the first failed at the reviewer and was diagnosed; the second, after the fix, completed.
- **Lead mistakes, recorded above:** a commit with a failing spec hidden by a pipe; a wrong completion read from a page; a wrong root cause logged first for the Ollama failure; a new high-severity budget issue introduced by the Ollama fix, caught by the re-review.

## After the clock

| Time | Who | What |
| :-- | :-- | :-- |
| 2026-12-17 12:45 | Claude (lead) | Restarting the dev server for the engineer's own test: every page returned 500. F2's custom log filter called `String#include?` on keys that can be Symbols. The 211-spec suite missed it, and the earlier dev servers had booted before the merge (initializers do not reload). Reproduced with a spec, fixed, `bin/ci` green (213 specs); signed-in pages checked in the browser. |
| 2026-12-17 12:55 | Engineer + Claude (lead) | Engineer asked for dark mode, a better interface and a Portuguese guide. Light/dark/system theme (applied before first paint), pipeline progress bar, severity counts and accents, product intro on sign-in pages; checked in the browser in both themes. Guide at `docs/guia-pt-br.md` with a manual test plan; its claims were checked against the code and three corrected before commit. `bin/ci` green: 217 specs. |
