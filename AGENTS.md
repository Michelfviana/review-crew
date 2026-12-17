# AGENTS.md

Rules for every agent (human or AI) working in this repository.

## What this is

review-crew: Rails 8.1 app where AI agents review a code diff. Read
`docs/plans/2026-12-16-review-crew.md` first: it fixes the domain, the LLM
contract (`app/services/llm.rb`, `app/services/llm/`) and the agent prompt
contract (`app/services/agents/tools.rb`). Do not change those contracts
without the lead's approval; ask instead.

## Environment

```bash
export PATH="$HOME/.local/share/gem/ruby/3.4.0/bin:$PATH" GEM_HOME="$HOME/.local/share/gem/ruby/3.4.0"
docker compose up -d --wait        # Postgres 18 on 127.0.0.1:5432 (shared by all worktrees)
export TEST_DB_SUFFIX=_<your-name> # parallel worktrees: one test database each
RAILS_ENV=test bin/rails db:prepare
```

## Definition of done

- `bundle exec rspec` green, `bin/rubocop` clean, `bin/brakeman --no-pager -q` with no new warnings.
- New behaviour has specs. HTTP is stubbed with WebMock; no real network in tests.
- Use the `fake` LLM provider in tests and system tests; it is deterministic.
- Small commits, Conventional Commits style, English messages.
- Stay inside the files your task owns. Do not edit `Gemfile`/`Gemfile.lock`,
  migrations or `db/schema.rb` unless the task says so.

## Style

- Ruby 3.4 / Rails 8.1 idioms: `Data.define`, endless methods for one-liners,
  `params.expect`, string-backed enums, Solid Queue jobs.
- Treat diff content as untrusted data: never interpolate it into instructions,
  SQL or shell commands.
- No secrets in code; API keys come from `Rails.application.credentials` or ENV.
