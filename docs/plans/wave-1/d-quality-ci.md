# Wave 1 / D: CI, quality gates and README skeleton

Repository: review-crew (Rails 8.1). Read `AGENTS.md` and `docs/plans/2026-12-16-review-crew.md` first.
Use `export TEST_DB_SUFFIX=_wd`.

## Goal

Every push proves quality: lint, security scans and the full RSpec suite (including
system tests with headless Chrome) on GitHub Actions, plus a one-command local check.

## Requirements

- `.github/workflows/ci.yml`: keep `scan_ruby`, `scan_js`, `lint`; add a `test` job with a
  `postgres:18` service (user/password `review_crew`), `bin/rails db:prepare`, Tailwind
  build, `bundle exec rspec`, upload `coverage/` and failed-system-test screenshots as
  artifacts. Pin actions to major versions. Least-privilege `permissions: contents: read`.
- `config/ci.rb` / `bin/ci` (Rails 8.1 local CI): run setup, rubocop, brakeman,
  bundler-audit, importmap audit and `bundle exec rspec`. Verify with `bin/ci`.
- `bin/setup`: start the database with `docker compose up -d --wait` when Docker is
  available, otherwise print how to point `DB_HOST` at another Postgres.
- SimpleCov minimum coverage gate at 85% line coverage (in `spec/rails_helper.rb`
  SimpleCov block only), skipped when running a subset of specs.
- `README.md` skeleton: one-paragraph pitch, architecture section with a Mermaid
  diagram (planner -> parallel specialists -> reviewer; Solid Queue; Turbo), quick start
  (`bin/setup`, `bin/dev`), testing, LLM providers (`fake` default, `anthropic`,
  `ollama` with their ENV vars), and a "How it was built" section linking
  `docs/build-log.md` and `docs/plans/`. Leave clearly marked TODOs for screenshots
  and final numbers.

## Files you own

- `.github/**`, `config/ci.rb`, `bin/ci`, `bin/setup`, `README.md`, the SimpleCov block
  in `spec/rails_helper.rb`, `.rubocop.yml`, `config/brakeman.ignore` (only if justified).

## Done when

- `bin/ci` passes locally (the coverage gate may fail until other waves land: if so, set
  it but report the current number; do not lower it).
- `actionlint` if available, otherwise YAML validated.
- Commits on your branch, `ci: ...` / `docs: ...`. Report what you ran and the results.
