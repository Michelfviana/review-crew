module Llm
  module Adapters
    class Ollama < HttpAdapter
      def chat(system:, messages:, tools: [], max_tokens: 2048)
        payload = {
          model: ENV.fetch("OLLAMA_MODEL", "qwen3:8b"),
          messages: [ { role: "system", content: system.to_s }, *map_history(messages) ],
          stream: false,
          options: { num_predict: max_tokens + thinking_tokens }
        }
        payload[:tools] = tools.map do |tool|
          { type: "function", function: { name: tool.name, description: tool.description, parameters: tool.input_schema } }
        end if tools.any?

        body = post_json(ENV.fetch("OLLAMA_URL", "http://localhost:11434"), "/api/chat", payload)
        map_response(body)
      end

      private

      # Local thinking models reason before answering, and that text counts
      # against num_predict. Without headroom the tool call gets cut off.
      def thinking_tokens = Integer(ENV.fetch("OLLAMA_THINKING_TOKENS", "8192"), 10)

      def map_history(messages)
        tool_names = {}

        messages.map do |message|
          mapped = { role: message.role.to_s, content: message.content.to_s }
          if message.role == :tool
            mapped[:tool_name] = tool_names.fetch(message.tool_call_id) do
              raise Error, "Ollama tool result has no matching assistant call"
            end
          elsif message.tool_calls.any?
            mapped[:tool_calls] = message.tool_calls.map.with_index do |call, index|
              tool_names[call.id] = call.name
              { type: "function", function: { index:, name: call.name, arguments: call.arguments } }
            end
          end
          mapped
        end
      end

      def map_response(body)
        message = response_field(body, "message", Hash)

        Response.new(
          content: response_field(message, "content", String).presence,
          tool_calls: response_field(message, "tool_calls", Array, default: []).map do |call|
            invalid_response! unless call.is_a?(Hash)

            function = response_field(call, "function", Hash)
            ToolCall.new(id: SecureRandom.uuid, name: response_field(function, "name", String),
              arguments: response_field(function, "arguments", Hash))
          end,
          input_tokens: token_count(body, "prompt_eval_count"),
          output_tokens: token_count(body, "eval_count"),
          stop_reason: stop_reason(body["done_reason"])
        )
      end
    end
  end
end
