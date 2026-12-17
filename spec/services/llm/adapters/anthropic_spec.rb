require "rails_helper"

RSpec.describe Llm::Adapters::Anthropic do
  subject(:llm) { Llm.client(:anthropic) }

  let(:url) { "https://api.anthropic.com/v1/messages" }
  let(:api_key) { "test-anthropic-key" }
  let(:user_message) { Llm::Message.new(role: :user, content: "Review this diff.") }
  let(:search) do
    Llm::Tool.new(name: "search", description: "Search the diff", input_schema: { "type" => "object" })
  end

  before do
    allow(Rails.application.credentials).to receive(:dig).with(:anthropic, :api_key).and_return(nil)
    allow(ENV).to receive(:[]).and_call_original
    allow(ENV).to receive(:[]).with("ANTHROPIC_API_KEY").and_return(api_key)
    allow(ENV).to receive(:fetch).and_call_original
    allow(ENV).to receive(:fetch).with("ANTHROPIC_MODEL", "claude-sonnet-5-5").and_return("claude-test")
  end

  def chat(**options)
    llm.chat(**{ system: "Review code.", messages: [ user_message ] }.merge(options))
  end

  it "sends system instructions, tools, and parallel tool results in one user message" do
    calls = [
      Llm::ToolCall.new(id: "toolu_1", name: "search", arguments: { "query" => "first" }),
      Llm::ToolCall.new(id: "toolu_2", name: "search", arguments: { "query" => "second" })
    ]
    messages = [
      user_message,
      Llm::Message.new(role: :assistant, content: "Checking both.", tool_calls: calls),
      Llm::Message.new(role: :tool, content: "one match", tool_call_id: "toolu_1"),
      Llm::Message.new(role: :tool, content: "no matches", tool_call_id: "toolu_2"),
      Llm::Message.new(role: :assistant, content: "Search complete."),
      Llm::Message.new(role: :user, content: "Summarize.")
    ]
    request = stub_request(:post, url).with(
      headers: { "x-api-key" => api_key, "anthropic-version" => "2026-10-21", "Content-Type" => "application/json" },
      body: {
        model: "claude-test", system: "Review code.", max_tokens: 512,
        tools: [ { name: "search", description: "Search the diff", input_schema: { type: "object" } } ],
        messages: [
          { role: "user", content: "Review this diff." },
          { role: "assistant", content: [
            { type: "text", text: "Checking both." },
            { type: "tool_use", id: "toolu_1", name: "search", input: { query: "first" } },
            { type: "tool_use", id: "toolu_2", name: "search", input: { query: "second" } }
          ] },
          { role: "user", content: [
            { type: "tool_result", tool_use_id: "toolu_1", content: "one match" },
            { type: "tool_result", tool_use_id: "toolu_2", content: "no matches" }
          ] },
          { role: "assistant", content: "Search complete." },
          { role: "user", content: "Summarize." }
        ]
      }
    ).to_return_json(body: {
      content: [ { type: "text", text: "Finished." } ], usage: {}, stop_reason: "end_turn"
    })

    expect(chat(messages:, tools: [ search ], max_tokens: 512).content).to eq("Finished.")
    expect(request).to have_been_requested.once
  end

  it "maps text blocks, tool calls, cached and uncached usage, and the stop reason" do
    stub_request(:post, url).to_return_json(body: {
      content: [
        { type: "text", text: "Checking " },
        { type: "tool_use", id: "toolu_3", name: "search", input: { filters: { path: "app.rb" } } },
        { type: "text", text: "the diff." }
      ],
      usage: { input_tokens: 12, cache_creation_input_tokens: 5, cache_read_input_tokens: 20, output_tokens: 7 },
      stop_reason: "tool_use"
    })

    expect(chat).to eq(Llm::Response.new(
      content: "Checking the diff.",
      tool_calls: [ Llm::ToolCall.new(id: "toolu_3", name: "search", arguments: { "filters" => { "path" => "app.rb" } }) ],
      input_tokens: 37, output_tokens: 7, stop_reason: "tool_use"
    ))
  end

  it "prefers Rails credentials and omits tools when none are provided" do
    allow(Rails.application.credentials).to receive(:dig).with(:anthropic, :api_key).and_return("test-credential")
    request = stub_request(:post, url).with(
      headers: { "x-api-key" => "test-credential" },
      body: { model: "claude-test", system: "Review code.", max_tokens: 2048,
              messages: [ { role: "user", content: "Review this diff." } ] }
    ).to_return_json(body: { content: [], stop_reason: "end_turn" })

    chat

    expect(request).to have_been_requested.once
  end

  it "raises a configuration error on chat when the key is missing" do
    allow(ENV).to receive(:[]).with("ANTHROPIC_API_KEY").and_return(nil)
    client = Llm.client(:anthropic)

    expect do
      client.chat(system: "Review code.", messages: [ user_message ])
    end.to raise_error(Llm::ConfigurationError, "Anthropic API key is missing")
    expect(WebMock).not_to have_requested(:post, url)
  end

  {
    429 => Llm::RateLimited, 500 => Llm::RetryableError,
    529 => Llm::RetryableError, 401 => Llm::Error
  }.each do |status, error_class|
    it "maps HTTP #{status} without exposing upstream details" do
      stub_request(:post, url).to_return_json(status:, body: { error: { message: "Request failed for #{api_key}\nPrivate diff contents" } })

      expect { chat }.to raise_error(error_class, "Provider returned HTTP #{status}") do |error|
        expect(error.class).to eq(error_class)
        expect(error.cause).to be_nil
      end
    end
  end

  {
    "missing content" => { error: "Private diff contents" },
    "non-array content" => { content: {} },
    "non-object block" => { content: [ nil ] },
    "missing block type" => { content: [ {} ] },
    "missing text" => { content: [ { type: "text" } ] },
    "non-string text" => { content: [ { type: "text", text: [] } ] },
    "missing tool ID" => { content: [ { type: "tool_use", name: "search", input: {} } ] },
    "non-object tool input" => { content: [ { type: "tool_use", id: "id", name: "search", input: [] } ] },
    "non-object usage" => { content: [], usage: nil },
    "non-integer token count" => { content: [], usage: { input_tokens: "4" } },
    "non-string stop reason" => { content: [], stop_reason: [] }
  }.each do |description, body|
    it "rejects #{description} in a successful response" do
      stub_request(:post, url).to_return_json(body:)

      expect { chat }.to raise_error(Llm::InvalidResponse, "Provider returned an invalid response") do |error|
        expect(error.cause).to be_nil
      end
    end
  end

  it "handles a non-JSON upstream error" do
    stub_request(:post, url).to_return(status: 502, body: "Bad Gateway")

    expect { chat }.to raise_error(Llm::RetryableError, "Provider returned HTTP 502")
  end

  it "maps read timeouts" do
    stub_request(:post, url).to_timeout

    expect { chat }.to raise_error(Llm::Timeout)
  end

  it "maps connection failures without including request details" do
    stub_request(:post, url).to_raise(Errno::ECONNREFUSED, api_key)

    expect { chat }.to raise_error(Llm::Timeout, "Provider request timed out or could not connect") do |error|
      expect(error.cause).to be_nil
    end
  end
end
