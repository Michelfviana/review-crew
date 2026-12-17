# Wave 3 / F2: authentication and access security fixes

Repository: review-crew (Rails 8.1), branch from `main`. Read `AGENTS.md`, the plan
in `docs/plans/2026-12-16-review-crew.md`, and the review in
`docs/reviews/2026-12-16-wave-3-codex.md`. Use `export TEST_DB_SUFFIX=_f2`.

Fix these review findings, each with a regression spec that fails before the fix:

1. **High (access part):** paid providers must need explicit entitlement.
   Add `users.paid_llm_access` (boolean, default false) with rake tasks
   `users:grant_paid[email]` / `users:revoke_paid[email]`. Only entitled users
   see or may submit a paid provider (anthropic, ollama when not local). Add a
   per-account daily token ceiling and a global daily ceiling for paid
   providers (ENV-configurable, safe defaults), enforced on create in a new
   `app/services/paid_usage_policy.rb`.
2. **High:** the password reset token must not appear in any URL path or log.
   Move it to a query parameter that is filtered, keep it out of the update
   URL (hidden field in the POST body), add it to the parameter filter.
3. **Medium:** add `diff` (and reset `token`) to `filter_parameter_logging`.
4. **Low:** a reset with a blank password must fail, and sessions are revoked
   only after the password digest really changed.
5. **Low:** Action Cable connections are identified by session; logout and
   password reset disconnect that session's sockets.
6. **Low (plausible):** make the run's Turbo stream subscription owner-scoped
   if it can be done without editing models (other workers own them);
   otherwise explain why the signed stream name is sufficient.

## Files you own

`app/controllers/**`, `app/channels/**`, `app/views/**`, `app/mailers/**`,
`app/models/user.rb`, `app/models/session.rb`, `app/models/current.rb`,
`app/services/paid_usage_policy.rb`, `config/routes.rb`,
`config/initializers/filter_parameter_logging.rb`, `lib/tasks/**`, a new
migration for `users`, and their specs. Do not touch `app/services/agents/**`,
`app/jobs/**`, `app/services/llm/**` or the `ReviewRun`/`AgentStep`/`Finding` models.

## Done when

`bundle exec rspec` green, `bin/rubocop` clean, `bin/brakeman --no-pager -q` clean.
Commits `fix(security): ...`. Report: per numbered item, the fix and its spec.
