# Wave 3 / F3: LLM adapters, diff parsing and production config fixes

Repository: review-crew (Rails 8.1), branch from `main`. Read `AGENTS.md`, the plan
in `docs/plans/2026-12-16-review-crew.md`, and the review in
`docs/reviews/2026-12-16-wave-3-codex.md`. Use `export TEST_DB_SUFFIX=_f3`.

Fix these review findings, each with a regression spec that fails before the fix:

1. **Medium:** a malformed but successful provider response (missing keys,
   wrong types, non-object tool input) must raise a sanitized `Llm::Error`,
   never a plain Ruby error. Provider error bodies must not reach logs or
   user-facing messages unsanitized (keep the key redaction).
2. **Medium:** `UnifiedDiff` must decode Git-quoted paths
   (`"a/sp ace.rb"`, octal escapes) and resolve the path from the file header;
   the fake planner/rules must never call string methods on a nil path.
3. **Medium:** production reset mail: canonical HTTPS host from ENV
   (`APP_HOST`), SMTP settings from credentials/ENV; boot must not fail when
   unset in development or test.
4. **Medium:** the documented Docker launch must process jobs: run Solid Queue
   in Puma by default in the container (`SOLID_QUEUE_IN_PUMA`), or document and
   ship a separate worker command; add a short "Deploy" section to the README.

## Files you own

`app/services/llm/**` (including `fake.rb` and `fake_rules.rb`),
`app/services/unified_diff.rb`, `config/environments/production.rb`,
`config/puma.rb`, `Dockerfile`, the README "Deploy" section, and their specs.
Do not touch `app/services/agents/**`, `app/jobs/**`, controllers, views or models.

## Done when

`bundle exec rspec` green, `bin/rubocop` clean, `bin/brakeman --no-pager -q` clean.
Commits `fix(llm): ...` / `fix(deploy): ...`. Report: per numbered item, the fix and its spec.
