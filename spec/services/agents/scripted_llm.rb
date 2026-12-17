# LLM double that replays a script. Each entry is a Llm::Response; the last one
# repeats forever. Requests are recorded for assertions.
class ScriptedLlm
  Request = Data.define(:system, :messages, :tools)

  attr_reader :requests

  def initialize(*responses)
    @responses = responses
    @requests = []
  end

  def chat(system:, messages:, tools: [], max_tokens: 2048)
    requests << Request.new(system:, messages:, tools:)
    @responses.size > 1 ? @responses.shift : @responses.first
  end
end

module ScriptedResponses
  def tool_response(name, arguments, id: "call_1")
    Llm::Response.new(tool_calls: [ Llm::ToolCall.new(id:, name:, arguments:) ], input_tokens: 10, output_tokens: 5)
  end

  def text_response(content) = Llm::Response.new(content:, input_tokens: 10, output_tokens: 5)
end

RSpec.configure { |config| config.include ScriptedResponses }
