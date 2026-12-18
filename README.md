# Review Crew

**A crew of AI agents that reviews your code.** Paste a diff and a planner, up to four specialists and a reviewer work through it as background jobs, live on the page, and deliver one ranked report. Built with Ruby on Rails 8.

![Final report with findings ranked by severity](docs/screenshots/report.png)

[The idea](#the-idea) · [What it does](#what-it-does) · [Screenshots](#screenshots) · [Run it](#quick-start) · [How it was built](#how-it-was-built) · [Guia em português](docs/guia-pt-br.md)

## The idea

A code review asks one person to look for security holes, slow queries, broken conventions and missing tests all at once. Review Crew splits that work the way a team would: each agent has a single concern, and a final reviewer merges the results, so you read one prioritized list and not four overlapping ones.

### Why I built it

This is a portfolio project with two goals:

1. **Show Ruby on Rails applied to a real problem:** background jobs, concurrency, live updates, authentication, security and automated tests.
2. **Show that I can build good software fast by orchestrating AI agents.** I set the direction, made the decisions and coordinated Claude and Codex working in parallel. The first complete version took **54 minutes**, and the [build log](docs/build-log.md) records every step with its time, mistakes included.

So agents appear twice: they are **what the product does** and **how it was built**.

<details>
<summary><b>Resumo em português</b></summary>

O Review Crew é uma equipe de agentes de IA que revisa código. Você cola um diff; um planner escolhe os especialistas (segurança, performance, convenções Rails e testes), eles analisam em paralelo e um reviewer junta tudo em um relatório único, ordenado por gravidade.

Fiz este projeto para o meu portfólio, para demonstrar Ruby on Rails em um problema real e mostrar que consigo construir software bem feito e rápido orquestrando agentes de IA. A primeira versão completa levou 54 minutos, e cada passo está registrado no [build log](docs/build-log.md), inclusive os erros. O passo a passo de uso está no [guia em português](docs/guia-pt-br.md).

</details>

## What it does

1. **You paste a diff**, such as the output of `git diff`, and choose a model: a scripted fake, a local Ollama model or Anthropic.
2. **The planner** reads it and picks the specialists it needs.
3. **The specialists** review it in parallel: security, performance, Rails conventions and tests. Each one can search the diff with tools before reporting.
4. **The reviewer** removes duplicates and false positives, ranks what is left and writes a summary.
5. **The page updates by itself** with each agent's status, tokens and time.

It reviews pasted diffs only: it does not connect to GitHub or change your code.

## Screenshots

The run below is real, on a local model (Ollama, `ornith-1.5:9b`, desktop GPU). It took 8 min 13 s and reduced 19 findings to 9. An [earlier run](docs/screenshots/report-ollama-dark.png) of the same diff took 4 min 14 s; time and findings vary between runs.

**1. Submit a diff**

![New review form with a sample diff](docs/screenshots/new-review.png)

**2. Watch the agents work in parallel**

![Three of five agents finished while two are still running](docs/screenshots/live-progress.png)

**3. See what each agent spent**

![Completed run with duration, tokens and findings](docs/screenshots/run-summary.png)

**4. Sign-in page** (the interface also has a light theme)

![Sign-in page with a summary of the agent flow](docs/screenshots/sign-in.png)

## Highlights

- **Agent flow on plain Rails:** Solid Queue jobs fan out to parallel
  specialists; a row-locked fan-in consolidates exactly once; Turbo 8 morph
  refreshes stream progress over Action Cable.
- **Pluggable models:** one `chat` contract for Anthropic, Ollama and a
  deterministic fake that runs the real orchestration path in tests and demos.
- **Defensive by default:** token budget reserved under a lock before every
  call, retries that never double-count, stuck-run recovery, tool calls
  validated against their schema, the diff treated as untrusted data, paid
  providers behind an explicit grant and daily caps.
- **Verified:** 217 specs (unit, request, channel, job, end-to-end browser),
  98% line coverage, RuboCop, Brakeman, bundler-audit, gitleaks, OSV-Scanner
  and Semgrep; `bin/ci` runs in about 20 seconds.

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
git clone https://github.com/Michelfviana/review-crew.git
cd review-crew
bin/setup --skip-server
bin/dev
```

Open http://localhost:3000. Running `bin/setup` by itself also starts the development server. To use an existing PostgreSQL server, set `DB_HOST` and supply `DB_PORT`, `DB_USER`, and `DB_PASSWORD` as needed. The database role must be able to create the development and test databases.

### Try it

1. Sign up with any email and password. Nothing is sent, and the account stays in your local database.
2. Choose **New review**, then **Load sample diff**, and give it a title.
3. Keep the **Fake** provider and submit. The agents advance live on the page until the ranked report appears. No API key is needed.

The fake provider returns scripted findings, so it shows the flow, not the review quality. For a real review, start [Ollama](https://ollama.com) with a model that supports tool calling, then restart the app with that model and choose **Ollama** in the form:

```sh
OLLAMA_MODEL=your-model bin/dev
```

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

One engineer, acting as orchestrator, built this in 54 minutes of wall-clock
time on 2026-12-16 (21:24 to 22:18 local, including a 4-minute pause to add a
Docker group), coordinating AI coding agents in isolated git worktrees through
Orca. Every step, including the mistakes,
is in the timestamped [build log](docs/build-log.md); `git log` is the
independent check. Dark mode, the interface polish, the Portuguese guide and one
bug fix came after those 54 minutes and are logged separately under "After the
clock".

| Wave | What | Who |
| --- | --- | --- |
| 0 | Plan, contracts, domain models, fake model | Claude (lead) |
| 1 | LLM adapters, agents, live UI, CI, in parallel | 4 workers: 2 Claude, 2 Codex |
| 2 | Job orchestration, end-to-end browser test | Claude (lead) |
| 3 | Security gate, cross-model review, 3 parallel fix workers, re-review, real-model runs | Codex review, 1 Claude + 2 Codex fixers, lead |

- **Plans first:** each worker got a self-contained brief with file ownership
  and acceptance checks ([plans](docs/plans/)), so parallel work merged without
  conflicts.
- **Cross-model review:** Codex reviewed the whole codebase read-only in a
  fresh session, separate from the workers that wrote it. Both review rounds are saved verbatim in
  [docs/reviews](docs/reviews/), with what was fixed and what was not.
- **Real-model testing:** the fake model kept tests fast; runs on a real local
  model found a failure the fake never could (a thinking model spending its
  whole output budget before calling its tool), which was reproduced, fixed
  spec-first and confirmed with a second real run.

## Known limitations

Open items from the [re-review](docs/reviews/2026-12-16-wave-3-codex-re-review.md),
left on purpose for this portfolio scope:

- **Recovery leases:** stuck-run recovery uses timestamps, not attempt
  generations; a worker that stalls for over 10 minutes and then returns could
  write after its step was re-dispatched.
- **Login during a password reset:** a login that verified the old password
  just before a reset commits can still create a session.
- **Prompt injection:** tool authority and schemas are enforced in code, but the
  verdict itself still depends on the model; there are no adversarial
  evaluations yet.
- **Ollama billing classification:** a loopback Ollama URL is treated as free;
  a local proxy to paid inference would bypass the paid-provider caps.
- **Ingress logs:** Rails filters the reset token, but a reverse proxy that logs
  full query strings would keep it.
