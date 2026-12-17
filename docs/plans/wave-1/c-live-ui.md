# Wave 1 / C: Live UI (Hotwire + Tailwind)

Repository: review-crew (Rails 8.1). Read `AGENTS.md` and `docs/plans/2026-12-16-review-crew.md` first.
Use `export TEST_DB_SUFFIX=_wc`.

## Goal

A clean, responsive UI where a signed-in user submits a diff and watches the agent run
update live, then reads the final report.

## Requirements

- Sign up: `RegistrationsController#new/create` (the auth generator only has sign in).
- `root "review_runs#index"`. `ReviewRunsController` `index` (current user's runs,
  newest first), `new`, `create`, `show`. Scope every query to `Current.user`.
  `params.expect(review_run: [:title, :diff, :llm_provider])`.
- `create`: `rate_limit to: 10, within: 1.minute, only: :create`; on success
  `ReviewRunJob.perform_later(@review_run)` (stub already exists) and redirect to `show`.
- "Load sample diff" on `new`: fills the textarea from `config/sample_diffs/risky.diff`
  (copy of `spec/fixtures/diffs/risky_controller.diff`) via a Stimulus controller or a
  plain link; no JS framework.
- Live updates with Turbo 8 page refreshes: add `broadcasts_refreshes` to `ReviewRun`
  and `broadcasts_refreshes_to ->(record) { record.review_run }` to `AgentStep` and
  `Finding` (these lines are the only model edits allowed); `turbo_stream_from @review_run`
  and morphing in the layout.
- `show`: status badge; a pipeline/timeline of agent steps (role, status, iterations,
  tokens, latency, error); final report: reviewer summary and kept findings ranked
  (`Finding.ranked`), with severity badges, location, body and suggestion; a collapsible
  section with discarded findings; the diff rendered with added/removed line colours.
- Tailwind only, accessible (labels, contrast, focus states), looks good in a portfolio
  screenshot. Empty states. Run duration and total tokens.

## Files you own

- `app/controllers/**` (except `concerns/authentication.rb`), `app/views/**`,
  `app/helpers/**`, `app/javascript/**`, `app/assets/**`, `config/routes.rb`,
  `config/sample_diffs/**`, the broadcast lines in the 3 models, `spec/requests/**`,
  `spec/system/**`, `spec/support/capybara.rb`.

## Done when

- Request specs: auth required, cross-user access returns 404, create enqueues the job,
  rate limit. System spec with Cuprite (headless Chrome is installed): sign up, load
  sample, submit, see the run page; and a show page with seeded steps/findings.
- `bundle exec rspec` green, `bin/rubocop` clean, `bin/brakeman --no-pager -q` clean.
- Commits on your branch, `feat(ui): ...`. Report with a screenshot path of the show page.
