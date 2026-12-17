module Llm
  Response = Data.define(:content, :tool_calls, :input_tokens, :output_tokens, :stop_reason) do
    def initialize(content: nil, tool_calls: [], input_tokens: 0, output_tokens: 0, stop_reason: nil)
      super
    end

    def tool_call(name) = tool_calls.find { |call| call.name == name }
  end
end
