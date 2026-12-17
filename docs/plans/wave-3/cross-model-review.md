# Wave 3: cross-model security and correctness review (read-only)

Repository: review-crew (Rails 8.1), branch `main`. Read `AGENTS.md` and
`docs/plans/2026-12-16-review-crew.md` first.

You are an independent reviewer from a different model family than the agents
that wrote most of this code. **Do not edit, commit or push anything.** Read
code and run read-only commands only (tests are fine: `export TEST_DB_SUFFIX=_review`).

## Scope

All application code: `app/`, `config/` (routes, environments, database,
cable, queue), `.github/workflows/`, `bin/setup`, `Dockerfile`, `compose.yaml`.

## Focus, in priority order

1. **Security:** authorization (can a user read or act on another user's run,
   through any controller, Turbo stream subscription or Action Cable channel?),
   authentication and session handling, password reset, rate limits, CSRF, XSS in
   views (findings and diffs are attacker-controlled text), SQL injection,
   ReDoS in `search_diff` (model-supplied regex), prompt injection through the diff,
   secrets handling and their redaction in errors and logs, SSRF via
   `OLLAMA_URL`, cost abuse (token budget, provider selection), CI permissions.
2. **Correctness under concurrency:** `ReviewRuns::FanIn` locking, job retries
   and idempotency (duplicated findings, double consolidation, stuck runs that
   never reach a terminal state), state machine transitions.
3. **Robustness:** LLM adapter error mapping, malformed model output, very large diffs.

## Deliverable

Report with `worker_done`. For each finding: severity (critical/high/medium/low),
`file:line`, the concrete failure scenario (inputs → wrong outcome), and a
suggested fix. Separate confirmed findings (you reproduced or traced them) from
plausible ones. Say explicitly which focus areas you checked and found clean.
Skip pure style nits.
