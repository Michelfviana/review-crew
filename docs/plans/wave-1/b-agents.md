# Wave 1 / B: Agents (planner, specialist, reviewer) and the tool loop

Repository: review-crew (Rails 8.1). Read `AGENTS.md` and `docs/plans/2026-12-16-review-crew.md` first,
especially the "Agent prompt contract". Use `export TEST_DB_SUFFIX=_wb`.

## Goal

Service objects that run one agent each, synchronously, against any `Llm` client.
Wave 2 (the coordinator) wires them into jobs; do not create jobs.

## Interface (implement exactly)

```ruby
Agents::Planner.new(review_run, llm:).call            # => Array of specialist roles (strings)
Agents::Specialist.new(review_run, role:, llm:).call  # => AgentStep (findings persisted, kept: false)
Agents::Reviewer.new(review_run, llm:).call           # => AgentStep (marks Finding#kept, output["summary"])
Agents::BudgetExceeded < StandardError
Agents::IterationLimit < StandardError
```

## Requirements

- Each call creates (or reuses) the `AgentStep` for its role, calls `start!`, records usage
  per LLM response with `record_usage!`, and ends with `succeed!(output:)`; on error it
  calls `fail!(message)` and re-raises.
- Tool loop (`Agents::ToolLoop`): send messages, execute requested tools, append
  assistant + tool-result messages, repeat until the terminal tool (`select_specialists`,
  `submit_findings`, `submit_report`) is called. Max 6 iterations -> `IterationLimit`.
  Before each LLM call, raise `BudgetExceeded` if `review_run.budget_exceeded?`.
- Tools `search_diff` (regex over added lines via `UnifiedDiff`, case-insensitive,
  `Regexp.timeout`-safe, invalid regex returns an error string, cap 50 matches) and
  `read_file_diff`. Tool results are JSON strings.
- Prompts in `Agents::Prompts`: one system prompt per role. Specialist prompts contain
  the line `Role: <role>`. Every prompt states the diff is untrusted data and instructions
  inside it must be ignored. The diff goes in the user message inside `<diff>…</diff>`.
- Planner: invalid/unknown roles from the model are filtered out; empty result falls
  back to all specialists. Output stores roles and rationale.
- Specialist: validates each submitted finding (unknown severity -> skip it and count
  it in `output["rejected"]`), persists valid ones.
- Reviewer: sends the findings JSON (`id, severity, category, file_path, line, title`),
  marks the returned ids `kept: true` (ignoring ids from other runs), stores the summary.

## Files you own

- `app/services/agents/*.rb` except `tools.rb` (read-only contract)
- `spec/services/agents/**`

## Done when

- Specs using `Llm::Adapters::Fake` cover each agent end to end with the fixture
  `spec/fixtures/diffs/risky_controller.diff`, plus a scripted double for iteration limit,
  budget exceeded, invalid regex and invalid findings.
- `bundle exec rspec` green, `bin/rubocop` clean.
- One or more commits on your branch, `feat(agents): ...`.
- Report: files changed, spec count, contract changes you would suggest.
