# Wave 3 / F1: flow robustness fixes

Repository: review-crew (Rails 8.1), branch from `main`. Read `AGENTS.md`, the plan
in `docs/plans/2026-12-16-review-crew.md`, and the review in
`docs/reviews/2026-12-16-wave-3-codex.md`. Use `export TEST_DB_SUFFIX=_f1`.

Fix these review findings, each with a regression spec that fails before the fix:

1. **High (budget part):** parallel specialists can overspend the run's token
   budget. Reserve tokens atomically before each LLM call (row lock or a
   conditional SQL update on the run; reserve `max_tokens` + an estimate of the
   input), and settle to actual usage afterwards. Refuse the call when the
   reservation does not fit (`Agents::BudgetExceeded`).
2. **Medium:** a specialist that hits a retryable error must stay non-terminal
   until its last attempt, so `ReviewRuns::FanIn` never advances past it.
3. **Medium:** stuck runs. If a transition commits and the enqueue is lost, the
   run never ends. Add a recurring recovery job (`config/recurring.yml`) that
   re-dispatches or fails non-terminal runs not updated for N minutes.
4. **Medium:** duplicate job delivery. Claim each step atomically (only one
   worker moves it to `running`), skip already-succeeded steps, and make
   consolidation run once.
5. **Medium:** `Agents::ToolLoop` must dispatch only tools offered to the current
   role and validate arguments; anything else gets an error tool result.
6. **Medium:** a reviewer response without `kept_finding_ids` (or other terminal
   arguments failing their schema) is an error, not "discard everything".
7. **Medium:** enforce the diff limit in bytes (`bytesize`), cap findings per
   specialist (e.g. 50) and tool output size.

## Files you own

`app/services/agents/**` (except `tools.rb`, which you may extend but not
break), `app/jobs/**`, `app/services/review_runs/**`, `app/models/review_run.rb`,
`app/models/agent_step.rb`, `app/models/finding.rb`, `config/recurring.yml`,
new migrations if you truly need a column (say so in your report), and their specs.
Do not touch controllers, views, `app/services/llm/**` or `unified_diff.rb`
(other workers own them).

## Done when

`bundle exec rspec` green, `bin/rubocop` clean, `bin/brakeman --no-pager -q` clean.
Commits `fix(flow): ...`. Report: per numbered item, the fix and its spec.
