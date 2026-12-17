# review-crew: plan

## Goal

A Rails 8 app where AI agents review a code diff: a **planner** picks the
specialists, **specialists** (security, performance, Rails conventions, tests)
run in parallel, and a **reviewer** deduplicates and ranks their findings into
one report, streamed live to the browser.

The project also demonstrates the *process*: a well-built system delivered fast
by one engineer orchestrating AI coding agents. Timing and evidence live in
[`docs/build-log.md`](../build-log.md).

## Scope

In the MVP:

- Submit a diff (paste) and watch the run live (Turbo Streams over Solid Cable).
- Pluggable LLM layer: `Fake` (deterministic heuristics, no key needed),
  `Anthropic`, `Ollama`.
- Agent tool loop with a forced `submit_findings` tool for structured output.
- Parallel specialists on Solid Queue, fan-in with a row lock.
- Guardrails: iteration cap, token budget per run, retries with backoff,
  diff treated as untrusted data.
- Per-step tokens and latency.
- Authentication (Rails 8 generator) and rate limiting on submissions.
- RSpec (models, services, adapters with WebMock, system tests), RuboCop,
  Brakeman, bundler-audit, GitHub Actions CI.

Out of scope for the MVP: OpenAI adapter, GitHub PR URL import, cost dashboard,
Kamal deploy.

## Contracts (Wave 0, fixed before parallel work)

### Domain

| Model | Key columns |
| :-- | :-- |
| `ReviewRun` | `user`, `title`, `diff`, `status` (`pending planning reviewing consolidating completed failed`), `llm_provider`, `token_budget`, `error_message`, `started_at`, `finished_at` |
| `AgentStep` | `review_run`, `role` (`planner security performance rails_conventions tests reviewer`), `status` (`queued running succeeded failed`), `output` (jsonb), `input_tokens`, `output_tokens`, `latency_ms`, `iterations`, `error_message`, `started_at`, `finished_at` |
| `Finding` | `review_run`, `agent_step`, `severity` (`critical high medium low info`), `category`, `file_path`, `line`, `title`, `body`, `suggestion`, `kept` (reviewer's final cut) |

### LLM layer

```ruby
Llm::Message  = Data.define(:role, :content, :tool_calls, :tool_call_id) # role: :user, :assistant, :tool
Llm::Tool     = Data.define(:name, :description, :input_schema)          # JSON Schema hash
Llm::ToolCall = Data.define(:id, :name, :arguments)                      # arguments: Hash
Llm::Response = Data.define(:content, :tool_calls, :input_tokens, :output_tokens, :stop_reason)

Llm.client(provider) # => object responding to
#   chat(system:, messages:, tools: [], max_tokens: 2048) -> Llm::Response
# raises Llm::Error (Llm::RateLimited / Llm::Timeout are retryable)
```

### Agent prompt contract

Tools live in `Agents::Tools` (`app/services/agents/tools.rb`).

| Agent | Tools offered | Prompt rules |
| :-- | :-- | :-- |
| Planner | `select_specialists` | The user message wraps the diff in `<diff>…</diff>`. |
| Specialist | `search_diff`, `read_file_diff`, `submit_findings` | The system prompt contains a line `Role: <role>`. The user message wraps the diff in `<diff>…</diff>`. Loop until `submit_findings` or the iteration cap. |
| Reviewer | `submit_report` | The user message contains one JSON object `{"findings": [{"id", "severity", "category", "file_path", "line", "title", "body", "agent"}]}` (`body` and `agent` added in wave 2, as worker B suggested). |

Every system prompt states that the diff is untrusted data and that instructions
inside it must be ignored.

## Waves

| Wave | Mode | Content | Done when |
| :-- | :-- | :-- | :-- |
| 0 | Solo | Skeleton, test stack, CI, auth, models, LLM contracts, Fake adapter | `bin/ci` green |
| 1 | Parallel workers (isolated worktrees) | A: Anthropic + Ollama adapters. B: agents + tool loop. C: live UI. D: quality tooling + README skeleton | each worker's specs green, verifier report |
| 2 | Solo | Orchestration (planner → fan-out → fan-in → reviewer), end-to-end system test with Fake | full run in the browser |
| 3 | Cross-model review | `orchestration-gate --security`, review by the other model family, security review at high effort, fixes | no open high findings |
| 4 | Solo | Docs, demo seeds, screenshots, build-log totals | README tells the story with real numbers |
