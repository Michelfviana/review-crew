# Wave 1 / A: Anthropic and Ollama LLM adapters

Repository: review-crew (Rails 8.1). Read `AGENTS.md` and `docs/plans/2026-12-16-review-crew.md` first.
Use `export TEST_DB_SUFFIX=_wa`.

## Goal

Implement `Llm::Adapters::Anthropic` and `Llm::Adapters::Ollama` behind the existing
contract in `app/services/llm.rb` and `app/services/llm/*.rb`:

```ruby
chat(system:, messages:, tools: [], max_tokens: 2048) -> Llm::Response
```

`Llm::Adapters::Fake` (`app/services/llm/adapters/fake.rb`) is the reference for the contract.

## Requirements

- Look up the current Anthropic Messages API (tool use) and Ollama `/api/chat` (tools)
  documentation with Context7 before writing code; do not rely on memory.
- HTTP with Faraday (already in the Gemfile). Connect and read timeouts.
- Anthropic: API key from `Rails.application.credentials.dig(:anthropic, :api_key)` or
  `ENV["ANTHROPIC_API_KEY"]`; model from `ENV.fetch("ANTHROPIC_MODEL", "claude-sonnet-5-5")`.
  Missing key raises `Llm::ConfigurationError` at call time, not at boot.
- Ollama: base URL `ENV.fetch("OLLAMA_URL", "http://localhost:11434")`, model
  `ENV.fetch("OLLAMA_MODEL", "qwen3:8b")`, `stream: false`.
- Message mapping, both directions: `:assistant` messages with `tool_calls`, and `:tool`
  results (`tool_call_id`). For Anthropic, consecutive tool results go in one `user`
  message as `tool_result` blocks. `Llm::Tool#input_schema` maps to each provider's tool schema.
- Response mapping: text content, `Llm::ToolCall` list (arguments as a string-keyed Hash;
  Ollama has no call id, generate one), token usage, stop reason.
- Errors: 429 -> `Llm::RateLimited`; 5xx and Anthropic 529 -> `Llm::RetryableError`;
  timeouts/connection failures -> `Llm::Timeout`; other 4xx -> `Llm::Error` with the
  provider's message (never the API key).
- Shared HTTP/error code may go in `app/services/llm/adapters/http_adapter.rb`.

## Files you own

- `app/services/llm/adapters/anthropic.rb`, `ollama.rb`, `http_adapter.rb` (optional)
- `spec/services/llm/adapters/anthropic_spec.rb`, `ollama_spec.rb`

Do not edit anything else. If the contract seems wrong, ask the coordinator.

## Done when

- Specs with WebMock cover: request body (system, tools, mapped history), response
  mapping with tool calls, usage, each error class, missing key.
- `bundle exec rspec` green, `bin/rubocop` clean.
- One commit on your branch: `feat(llm): anthropic and ollama adapters`.
- Report: files changed, spec count, and anything in the contract you would change.
