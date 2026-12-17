# Review Crew

Review Crew turns a pasted code diff into a ranked review report. A planner selects the relevant specialists, who review the diff in parallel for security, performance, Rails conventions, and test coverage. A reviewer consolidates their findings, and the browser shows progress as the review runs.

## Architecture

```mermaid
flowchart LR
    Submit["Submit a diff"] --> Planner
    subgraph Jobs["Solid Queue"]
        Planner --> Security
        Planner --> Performance
        Planner --> Rails["Rails conventions"]
        Planner --> Tests
        Security --> Reviewer
        Performance --> Reviewer
        Rails --> Reviewer
        Tests --> Reviewer
    end
    Planner --> Updates["Turbo Streams"]
    Security --> Updates
    Performance --> Updates
    Rails --> Updates
    Tests --> Updates
    Reviewer --> Updates
    Updates --> Browser["Live progress and ranked report"]
```

## Quick start

Install the Ruby version in `.ruby-version` and Docker with Compose, then run:

```sh
bin/setup --skip-server
bin/dev
```

Open http://localhost:3000. Running `bin/setup` by itself also starts the development server. To use an existing PostgreSQL server, set `DB_HOST` and supply `DB_PORT`, `DB_USER`, and `DB_PASSWORD` as needed. The database role must be able to create the development and test databases.

## Testing

Install Chrome or Chromium for the headless system specs and run `bin/ci`. It prepares the test database, builds Tailwind CSS, runs RuboCop and the security audits, and executes the full RSpec suite. Full runs require 85% line coverage. GitHub Actions publishes the coverage report and any screenshots captured by failing system specs.

To run a focused spec after setup, use `bundle exec rspec spec/models/review_run_spec.rb`. Set a distinct `TEST_DB_SUFFIX` for each parallel worktree.

## LLM providers

| Provider | Configuration |
| --- | --- |
| `fake` (default) | Deterministic local responses. No credentials required. |
| `anthropic` | Set `ANTHROPIC_API_KEY` or configure `anthropic.api_key` in Rails credentials. Use `ANTHROPIC_MODEL` to select a model. |
| `ollama` | Set `OLLAMA_URL` to the Ollama server URL (defaults to `http://localhost:11434`). Use `OLLAMA_MODEL` to select an installed model. `OLLAMA_THINKING_TOKENS` (default 8192) adds output room for models that reason before calling a tool. |

## Deploy

Run the production image behind an HTTPS reverse proxy. Set these values in an
environment file kept outside the repository.

- Set `APP_HOST` to the public hostname, such as `reviews.example.com`. Password
  reset links use HTTPS.
- Set `DB_HOST` to a PostgreSQL server reachable from the container and set
  `REVIEW_CREW_DATABASE_PASSWORD` for the `review_crew` role. Provision the
  primary, cache, queue, and cable databases listed in `config/database.yml`, or
  let the entrypoint create them with a role that has permission.
- Supply `RAILS_MASTER_KEY` for Rails credentials, or set `SECRET_KEY_BASE` if
  using environment variables for all secrets.
- Set `SMTP_ADDRESS`, `SMTP_USER_NAME`, and `SMTP_PASSWORD` for the mail relay.
  `SMTP_PORT` defaults to 587 and `SMTP_AUTHENTICATION` to `plain`. The relay
  must support STARTTLS. You can also set the corresponding snake-case keys
  under `smtp` in Rails credentials. Environment values take precedence.
- Set `MAIL_FROM` to a sender your relay has verified, such as
  `Review Crew <reviews@example.com>`.

```sh
docker build -t review_crew .
docker run -d -p 80:80 --env-file /path/to/review-crew.env --name review_crew review_crew
```

The image enables Solid Queue in Puma, so the same container serves requests
and processes review and mail jobs.

## How it was built

One engineer coordinated AI coding agents across isolated worktrees. The [build log](docs/build-log.md) records the work and verification, and the [plans](docs/plans/) define the contracts and scope for each wave.

- **TODO:** Add screenshots of a live run and its final report.
- **TODO:** Publish final build time, test count, and coverage.
