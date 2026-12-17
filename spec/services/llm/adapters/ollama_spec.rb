require "rails_helper"

RSpec.describe Llm::Adapters::Ollama do
  subject(:llm) { Llm.client(:ollama) }

  let(:base_url) { "http://ollama.example.test:11434" }
  let(:url) { "#{base_url}/api/chat" }
  let(:user_message) { Llm::Message.new(role: :user, content: "Review this diff.") }
  let(:search) do
    Llm::Tool.new(name: "search", description: "Search the diff", input_schema: { "type" => "object" })
  end
  let(:read) do
    Llm::Tool.new(name: "read", description: "Read a file", input_schema: { "type" => "object" })
  end

  before do
    allow(ENV).to receive(:fetch).and_call_original
    allow(ENV).to receive(:fetch).with("OLLAMA_URL", "http://localhost:11434").and_return(base_url)
    allow(ENV).to receive(:fetch).with("OLLAMA_MODEL", "qwen3:8b").and_return("qwen-test")
    allow(ENV).to receive(:fetch).with("OLLAMA_THINKING_TOKENS", "8192").and_return("0")
  end

  def chat(**options)
    llm.chat(**{ system: "Review code.", messages: [ user_message ] }.merge(options))
  end

  it "sends the generated call IDs back as Ollama tool names on a follow-up" do
    initial_request = stub_request(:post, url).with(body: {
      model: "qwen-test", stream: false, options: { num_predict: 512 },
      tools: [
        { type: "function", function: { name: "search", description: "Search the diff", parameters: { type: "object" } } },
        { type: "function", function: { name: "read", description: "Read a file", parameters: { type: "object" } } }
      ],
      messages: [ { role: "system", content: "Review code." }, { role: "user", content: "Review this diff." } ]
    }).to_return_json(body: {
      message: { role: "assistant", content: "", tool_calls: [
        { function: { name: "search", arguments: { query: "first" } } },
        { function: { name: "read", arguments: { path: "app.rb" } } }
      ] },
      prompt_eval_count: 12, eval_count: 7, done_reason: "stop"
    })

    first = chat(tools: [ search, read ], max_tokens: 512)
    search_call, read_call = first.tool_calls
    expect(first).to eq(Llm::Response.new(tool_calls: [
      Llm::ToolCall.new(id: search_call.id, name: "search", arguments: { "query" => "first" }),
      Llm::ToolCall.new(id: read_call.id, name: "read", arguments: { "path" => "app.rb" })
    ], input_tokens: 12, output_tokens: 7, stop_reason: "stop"))
    expect(first.tool_calls.map(&:id)).to all(be_present)
    expect(first.tool_calls.map(&:id).uniq.size).to eq(2)
    expect(initial_request).to have_been_requested.once

    history = [
      user_message,
      Llm::Message.new(role: :assistant, tool_calls: first.tool_calls),
      Llm::Message.new(role: :tool, content: "file contents", tool_call_id: read_call.id),
      Llm::Message.new(role: :tool, content: "one match", tool_call_id: search_call.id)
    ]
    follow_up = stub_request(:post, url).with(body: {
      model: "qwen-test", stream: false, options: { num_predict: 2048 },
      messages: [
        { role: "system", content: "Review code." },
        { role: "user", content: "Review this diff." },
        { role: "assistant", content: "", tool_calls: [
          { type: "function", function: { index: 0, name: "search", arguments: { query: "first" } } },
          { type: "function", function: { index: 1, name: "read", arguments: { path: "app.rb" } } }
        ] },
        { role: "tool", tool_name: "read", content: "file contents" },
        { role: "tool", tool_name: "search", content: "one match" }
      ]
    }).to_return_json(body: {
      message: { role: "assistant", content: "Finished." },
      prompt_eval_count: 20, eval_count: 3, done_reason: "stop"
    })

    expect(chat(messages: history)).to eq(Llm::Response.new(
      content: "Finished.", input_tokens: 20, output_tokens: 3, stop_reason: "stop"
    ))
    expect(follow_up).to have_been_requested.once
  end

  # Thinking models spend output tokens reasoning before the tool call; without
  # headroom a real reviewer turn ended at the cap with no call (done_reason=length).
  it "adds thinking headroom to the output cap" do
    allow(ENV).to receive(:fetch).with("OLLAMA_THINKING_TOKENS", "8192").and_call_original
    request = stub_request(:post, url).with(body: hash_including(options: { num_predict: 2048 + 8192 }))
                                      .to_return_json(body: { message: { role: "assistant", content: "ok" } })

    chat(max_tokens: 2048)

    expect(request).to have_been_requested
  end

  it "rejects a tool result without a matching assistant call" do
    result = Llm::Message.new(role: :tool, content: "one match", tool_call_id: "unknown")

    expect { chat(messages: [ user_message, result ]) }.to raise_error(Llm::Error, "Ollama tool result has no matching assistant call")
    expect(WebMock).not_to have_requested(:post, url)
  end

  { 429 => Llm::RateLimited, 503 => Llm::RetryableError, 404 => Llm::Error }.each do |status, error_class|
    it "maps HTTP #{status} without exposing upstream details" do
      stub_request(:post, url).to_return_json(status:, body: { error: "Private diff contents" })

      expect { chat }.to raise_error(error_class, "Provider returned HTTP #{status}") do |error|
        expect(error.class).to eq(error_class)
      end
    end
  end

  {
    "missing message" => { error: "Private diff contents" },
    "non-object message" => { message: [] },
    "missing content" => { message: {} },
    "non-string content" => { message: { content: {} } },
    "non-array tool calls" => { message: { content: "", tool_calls: {} } },
    "non-object function" => { message: { content: "", tool_calls: [ { function: [] } ] } },
    "missing function name" => { message: { content: "", tool_calls: [ { function: { arguments: {} } } ] } },
    "non-object arguments" => { message: { content: "", tool_calls: [ { function: { name: "search", arguments: "{}" } } ] } },
    "negative token count" => { message: { content: "" }, eval_count: -1 },
    "non-string stop reason" => { message: { content: "" }, done_reason: {} }
  }.each do |description, body|
    it "rejects #{description} in a successful response" do
      stub_request(:post, url).to_return_json(body:)

      expect { chat }.to raise_error(Llm::InvalidResponse, "Provider returned an invalid response") do |error|
        expect(error.cause).to be_nil
      end
    end
  end

  it "maps read timeouts" do
    stub_request(:post, url).to_timeout

    expect { chat }.to raise_error(Llm::Timeout)
  end

  it "maps connection failures" do
    stub_request(:post, url).to_raise(Errno::ECONNREFUSED)

    expect { chat }.to raise_error(Llm::Timeout)
  end

  it "raises an LLM error for a malformed JSON success response" do
    stub_request(:post, url).to_return(status: 200, body: "Invalid JSON")

    expect { chat }.to raise_error(Llm::InvalidResponse, "Provider returned an invalid JSON response")
  end

  it "rejects invalid UTF-8 without exposing the response content" do
    stub_request(:post, url).to_return(status: 200, body: "{\"message\":{\"content\":\"private \xFF\"}}".b)

    expect { chat }.to raise_error(Llm::InvalidResponse, "Provider returned an invalid JSON response")
  end
end
